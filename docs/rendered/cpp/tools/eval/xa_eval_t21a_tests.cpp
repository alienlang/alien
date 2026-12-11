// [Alien pure view (cpp) | 18 fns, 0 structs | 12 effectful]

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
template <typename A, typename F> inline AlVal al_and(const A& a, F&& b) { return al_truthy(a) ? AlVal(b()) : AlVal(nullptr); }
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
template <typename... Args> inline std::string al_cat(const Args&... args) {
  std::string out;
  (out.append(al_str(args)), ...);
  return out;
}

/// Part 1: basic, generic, phantom, effect-param, affine, chained, and module-scoped newtypes with erased semantics.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t21a_core() {
  const auto env = xae_make_env();
  return al_and(
    xae_assert_run(
      "t21a-basic-erased-values",
      "(newtype UserId i64)\n         (newtype Price f64 amount)\n         (newtype (Id a) i64)\n         (newtype (Tagged a) a)\n         (newtype Scores (vec i64))\n         (let ((u (make-userid 42))\n               (p (make-price 3.5))\n               (id (make-id 7))\n               (tg (make-tagged \"hi\"))\n               (sc (make-scores (vec 10 20))))\n           (list u (vecp u) (equal u 42)\n                 (userid-val u) (userid-with-val u 99) (userid-p u) (userid-p \"bad\")\n                 (price-amount p) (price-with-amount p 1.25) (price-p 2.5) (price-p 1)\n                 (id-val id) (id-p 9) (id-p \"x\")\n                 (tagged-val tg) (tagged-p \"any\") (tagged-p 123) (tagged-p nil)\n                 (at (scores-val sc) 1)))",
      al_list(
        int64_t{42},
        nullptr,
        true,
        int64_t{42},
        int64_t{99},
        true,
        nullptr,
        3.5,
        1.25,
        true,
        nullptr,
        int64_t{7},
        true,
        nullptr,
        "hi",
        true,
        true,
        true,
        int64_t{20}
      ),
      env
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_run(
          "t21a-effparam-and-affine",
          "(newtype (Cb !e) (fn (i64) i64 !e))\n         (newtype Buf (!vec i64))\n         (newtype (Ids a) (!vec a))\n         (def- peek ((b &Buf)) -> i64 (vec-ref (buf-val b) 0))\n         (def- fill ((b !Buf)) -> Buf (make-buf (vec-set (buf-val b) 0 9)))\n         (def- id-buf ((b Buf)) -> Buf b)\n         (def- peek-ids ((x (&Ids i64))) -> i64 (vec-ref (ids-val x) 0))\n         (def- keep-ids ((x (!Ids i64))) -> (Ids i64) x)\n         (def run ((c (Cb !pure)) (b !Buf)) -> i64\n           (let (((b2 !Buf) (id-buf b))\n                 ((ids (!Ids i64)) (keep-ids (make-ids (vec 3 4)))))\n             (+ (funcall (cb-val c) 10) (+ (peek b2) (+ (peek (fill b2)) (peek-ids ids))))))\n         (run (make-cb (lambda ((x i64)) -> i64 (+ x 5))) (make-buf (vec 7 8)))",
          int64_t{34},
          env
        ),
        [&]() -> AlVal {
          return al_and(
            xae_assert_run(
              "t21a-module-borrow-unique-newtype",
              "(module bm\n           (export Buf make-buf buf-val peek)\n           (newtype Buf (!vec i64))\n           (def peek ((b &Buf)) -> i64 (vec-ref (buf-val b) 0)))\n         (import bm :as m)\n         (def- read-m ((b &m/Buf)) -> i64 (m/peek b))\n         (def- pass-m ((b !m/Buf)) -> m/Buf b)\n         (read-m (pass-m (m/make-buf (vec 42 1))))",
              int64_t{42},
              env
            ),
            [&]() -> AlVal {
              return al_and(
                xae_assert_run(
                  "t21a-chain-and-reverse-order",
                  "(newtype Outer Inner)\n         (newtype Inner i64)\n         (def f ((x Outer)) -> i64 (outer-val x))\n         (list (f (make-outer (make-inner 55))) (outer-p 55) (outer-p \"no\"))",
                  al_list(int64_t{55}, true, nullptr),
                  env
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_assert_run(
                      "t21a-module-newtype",
                      "(module acct\n           (export UserId make-userid userid-val userid-with-val userid-p)\n           (newtype UserId i64))\n         (import acct :as a)\n         (def f ((u a/UserId)) -> i64 (a/userid-val (a/userid-with-val u (+ (a/userid-val u) 1))))\n         (list (f (a/make-userid 41)) (a/userid-p 41) (a/userid-p \"x\"))",
                      al_list(int64_t{42}, true, nullptr),
                      env
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_assert_run(
                          "t21a-struct-with-newtype-fields",
                          "(newtype Meters f64)\n         (struct Pt (x Meters) (y Meters))\n         (let ((p (make-pt (make-meters 1.5) (make-meters 2.5))))\n           (f64+ (meters-val (pt-x p)) (meters-val (pt-y p))))",
                          4.0,
                          env
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_assert_run(
                              "t21a-macros-import-compat",
                              "(import macros)\n         (newtype Score i64)\n         (score-val (make-score 42))",
                              int64_t{42},
                              env
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xae_assert_run(
                                  "t21a-macros-qualified-compat",
                                  "(import macros :as m)\n         (m/newtype Score i64)\n         (macros/newtype Bonus i64 pts)\n         (+ (score-val (make-score 40)) (bonus-pts (make-bonus 2)))",
                                  int64_t{42},
                                  env
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_assert_run(
                                      "t21a-type-patterns",
                                      "(newtype UserId i64)\n         (newtype Outer UserId)\n         (newtype Flag bool)\n         (newtype (Id a) i64)\n         (newtype (Tagged a) a)\n         (module pm (export Key make-key key-val) (newtype Key i64))\n         (import pm :as p)\n         (def f ((x (or UserId str))) -> i64\n           (match x ((: u UserId) (userid-val u)) ((: s str) (len s))))\n         (def f-chain ((x (or Outer str))) -> i64\n           (match x ((: u Outer) (userid-val (outer-val u))) ((: s str) 0)))\n         (def f-opt ((x (? UserId))) -> i64\n           (match x ((: u (? UserId)) (if (null u) -1 (userid-val u))) (_ -2)))\n         (def f-or ((x any)) -> i64\n           (match x ((: u (or UserId str)) (if (stringp u) 100 (userid-val u))) (_ -9)))\n         (def f-gen ((x (or (Id str) str))) -> i64\n           (match x ((: u (Id str)) (id-val u)) ((: s str) 0)))\n         (def f-any ((x any)) -> bool\n           (match x ((: u (Tagged i64)) t) (_ nil)))\n         (def f-bool ((x (or Flag i64))) -> i64\n           (match x ((: b Flag) (if (flag-val b) 1 0)) ((: n i64) n)))\n         (def f-mod ((x (or p/Key str))) -> i64\n           (match x ((: k p/Key) (p/key-val k)) ((: s str) 0)))\n         (list (f (make-userid 42)) (f \"abc\")\n               (f-chain (make-outer (make-userid 7))) (f-chain \"no\")\n               (f-opt (make-userid 9)) (f-opt nil)\n               (f-or (make-userid 11)) (f-or \"hi\") (f-or 3.5)\n               (f-gen (make-id 5)) (f-gen \"x\")\n               (f-any \"anything\") (f-any nil)\n               (f-bool (make-flag t)) (f-bool (make-flag nil)) (f-bool 88)\n               (f-mod (p/make-key 19)) (f-mod \"z\"))",
                                      al_list(
                                        int64_t{42},
                                        int64_t{3},
                                        int64_t{7},
                                        int64_t{0},
                                        int64_t{9},
                                        int64_t{-1},
                                        int64_t{11},
                                        int64_t{100},
                                        int64_t{-9},
                                        int64_t{5},
                                        int64_t{0},
                                        true,
                                        true,
                                        int64_t{1},
                                        int64_t{0},
                                        int64_t{88},
                                        int64_t{19},
                                        int64_t{0}
                                      ),
                                      env
                                    ),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xae_assert_run(
                                          "t21a-newtype-as-binder-and-param",
                                          "(def f ((newtype i64)) -> i64 (+ newtype 1))\n         (def g () -> i64\n           (let ((newtype 5))\n             (let* ((newtype (+ newtype 10))\n                    (fn-nt (lambda ((newtype i64)) -> i64 (+ newtype 2))))\n               (+ (funcall fn-nt newtype) (f 41)))))\n         (let ((newtype (lambda ((x i64)) -> i64 (+ x 3))))\n           (list (f 41) (g) (newtype 10)))",
                                          al_list(int64_t{42}, int64_t{59}, int64_t{13}),
                                          env
                                        ),
                                        [&]() -> AlVal {
                                          return xae_assert_run(
                                            "t21a-macro-generated-newtype",
                                            "(defmacro def-nt (n) `(newtype ,n i64))\n         (def-nt GenId)\n         (genid-val (make-genid 77))",
                                            int64_t{77},
                                            env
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
        }
      );
    }
  );
}

/// Part 2: runtime representation guards on helpers and refined newtypes under --check-contracts.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t21a_guards_and_contracts() {
  const auto env = xae_make_env();
  const auto env_ct = xae_make_env_ct();
  return al_and(
    xae_assert_err_msg(
      "t21a-guard-make-bigint-overflow",
      "(newtype UserId i64) (make-userid 9999999999999999999999)",
      "i64 overflow",
      env
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_err_msg(
          "t21a-guard-make-mismatch",
          "(newtype UserId i64) (make-userid \"bad\")",
          "Type error: expected i64, got str",
          env
        ),
        [&]() -> AlVal {
          return al_and(
            xae_assert_err_msg(
              "t21a-guard-acc-mismatch",
              "(newtype UserId i64) (userid-val \"bad\")",
              "Type error: expected i64, got str",
              env
            ),
            [&]() -> AlVal {
              return al_and(
                xae_assert_err_msg(
                  "t21a-guard-with-first-mismatch",
                  "(newtype UserId i64) (userid-with-val \"bad\" 10)",
                  "Type error: expected i64, got str",
                  env
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_assert_err_msg(
                      "t21a-guard-with-second-mismatch",
                      "(newtype UserId i64) (userid-with-val (make-userid 1) \"bad\")",
                      "Type error: expected i64, got str",
                      env
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_assert_err_msg(
                          "t21a-guard-f64-mismatch",
                          "(newtype Price f64 amount) (make-price \"bad\")",
                          "Runtime type error",
                          env
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_assert_run(
                              "t21a-refined-unchecked",
                              "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n         (list (port-val (make-port 0)) (port-p 0) (port-p \"bad\"))",
                              al_list(int64_t{0}, true, nullptr),
                              env
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xae_assert_run(
                                  "t21a-refined-checked-ok",
                                  "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n         (let ((p (make-port 80)))\n           (list (port-val p) (port-val (port-with-val p 443)) (port-p 0)))",
                                  al_list(int64_t{80}, int64_t{443}, true),
                                  env_ct
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_assert_err_msg(
                                      "t21a-refined-checked-make-trap",
                                      "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n         (make-port 0)",
                                      "Contract violation (requires) in make-port",
                                      env_ct
                                    ),
                                    [&]() -> AlVal {
                                      return xae_assert_err_msg(
                                        "t21a-refined-checked-with-trap",
                                        "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n         (port-with-val (make-port 80) 70000)",
                                        "Contract violation (requires) in port-with-val",
                                        env_ct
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
    }
  );
}

/// Part 3: exact Section 2.10 diagnostics 1-9, 10 (reserved defmacro), 16 (cycles), 17 (length param), and ->>.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t21a_diagnostics() {
  const auto env = xae_make_env();
  return al_and(
    xae_assert_err_msg(
      "t21a-diag-1-invalid-type-name",
      "(newtype or i64)",
      "newtype: invalid type name or",
      env
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_err_msg(
          "t21a-diag-2-invalid-type-header",
          "(newtype 123 i64)",
          "newtype: invalid type header 123",
          env
        ),
        [&]() -> AlVal {
          return al_and(
            xae_assert_err_msg(
              "t21a-diag-3-empty-generic-header",
              "(newtype (Box) i64)",
              "newtype: generic type header expects at least 1 type parameter (box)",
              env
            ),
            [&]() -> AlVal {
              return al_and(
                xae_assert_err_msg(
                  "t21a-diag-4-invalid-type-param",
                  "(newtype (Box tuple) (list tuple))",
                  "newtype: invalid type parameter tuple",
                  env
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_assert_err_msg(
                      "t21a-diag-5-dup-type-param",
                      "(newtype (Bad a a) a)",
                      "newtype: duplicate type parameter a",
                      env
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_assert_err_msg(
                          "t21a-diag-6-invalid-base-nil",
                          "(newtype Bad !nil)",
                          "newtype: invalid base type !nil",
                          env
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_assert_err_msg(
                              "t21a-diag-6-invalid-base-123",
                              "(newtype Bad !123)",
                              "newtype: invalid base type !123",
                              env
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xae_assert_err_msg(
                                  "t21a-diag-7-invalid-field-p",
                                  "(newtype Bad i64 p)",
                                  "newtype: invalid field name p",
                                  env
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_assert_err_msg(
                                      "t21a-diag-7-invalid-field-underscore",
                                      "(newtype Bad i64 _)",
                                      "newtype: invalid field name _",
                                      env
                                    ),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xae_assert_err_msg(
                                          "t21a-diag-8-arity-short",
                                          "(newtype Bad)",
                                          "newtype: expected (newtype Name BaseType [field-name])",
                                          env
                                        ),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xae_assert_err_msg(
                                              "t21a-diag-8-arity-extra",
                                              "(newtype Bad i64 val extra)",
                                              "newtype: expected (newtype Name BaseType [field-name])",
                                              env
                                            ),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xae_assert_err_msg(
                                                  "t21a-diag-9-nested",
                                                  "(def f () (newtype Bad i64) 1) (f)",
                                                  "newtype: a newtype declaration is only allowed at top level or directly inside a module",
                                                  env
                                                ),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    xae_assert_err_msg(
                                                      "t21a-diag-9-nested-let",
                                                      "(let ((x 1)) (newtype Foo i64) x)",
                                                      "newtype: a newtype declaration is only allowed at top level or directly inside a module",
                                                      env
                                                    ),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        xae_assert_err_msg(
                                                          "t21a-diag-10-defmacro-reserved",
                                                          "(defmacro newtype (x) x)",
                                                          "Cannot define defmacro with reserved name: newtype",
                                                          env
                                                        ),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            xae_assert_err_msg(
                                                              "t21a-diag-14-bang-non-fbip",
                                                              "(newtype UserId i64) (def f ((u !UserId)) -> i64 0) 1",
                                                              "Type error: !userid is not a unique type: newtype userid erases to i64, which has no unique form",
                                                              env
                                                            ),
                                                            [&]() -> AlVal {
                                                              return al_and(
                                                                xae_assert_err_msg(
                                                                  "t21a-diag-15-amp-non-fbip",
                                                                  "(newtype UserId i64) (def f ((u &UserId)) -> i64 0) 1",
                                                                  "Type error: &userid is not a borrow type: newtype userid erases to i64, which has no borrowed form",
                                                                  env
                                                                ),
                                                                [&]() -> AlVal {
                                                                  return al_and(
                                                                    xae_assert_err_msg(
                                                                      "t24-diag-14-bang-plain-container",
                                                                      "(newtype Scores f64-vec) (def f ((u !Scores)) -> i64 0) 1",
                                                                      "Type error: !scores is not a unique type: newtype scores erases to f64-vec, which has no unique form",
                                                                      env
                                                                    ),
                                                                    [&]() -> AlVal {
                                                                      return al_and(
                                                                        xae_assert_run(
                                                                          "t24-amp-plain-container-bases",
                                                                          "(newtype Names (vec str)) (newtype Ids i64-vec) (newtype Tab (map str i64)) (newtype Text strbuf)\n         (def- nn ((n &Names)) -> i64 (vec-len (names-val n)))\n         (def- il ((m &Ids)) -> i64 (i64-vec-len (ids-val m)))\n         (def- tg ((m &Tab)) -> i64 (map-get-or (tab-val m) \"a\" 0))\n         (def- relend ((n &Names)) -> i64 (+ (nn n) (nn n)))\n         (list (relend (make-names (vec \"a\" \"b\"))) (il (make-ids (i64-vec-make 3 0)))\n               (tg (make-tab (put (map) \"a\" 7))))",
                                                                          al_list(int64_t{4}, int64_t{3}, int64_t{7}),
                                                                          env
                                                                        ),
                                                                        [&]() -> AlVal {
                                                                          return al_and(
                                                                            xae_assert_run(
                                                                              "t24-qq-pack-dyn-macro",
                                                                              "(trait (Get a) (get-v ((x a)) -> i64))\n         (impl (Get i64) (def get-v ((x i64)) -> i64 (+ x 1)))\n         (defmacro pk (e) `(pack-dyn Get ,e))\n         (defmacro pkt (tr e) `(pack-dyn ,tr ,e))\n         (list (get-v (pk 41)) (get-v (pkt Get 1)))",
                                                                              al_list(int64_t{42}, int64_t{2}),
                                                                              env
                                                                            ),
                                                                            [&]() -> AlVal {
                                                                              return al_and(
                                                                                xae_assert_err_msg(
                                                                                  "t24-qq-pack-dyn-unknown-trait",
                                                                                  "(trait (Get a) (get-v ((x a)) -> i64))\n         (impl (Get i64) (def get-v ((x i64)) -> i64 (+ x 1)))\n         (defmacro pkt (tr e) `(pack-dyn ,tr ,e))\n         (get-v (pkt Nope 1))",
                                                                                  "Type error: unknown trait nope in a dyn type",
                                                                                  env
                                                                                ),
                                                                                [&]() -> AlVal {
                                                                                  return al_and(
                                                                                    xae_assert_err_msg(
                                                                                      "t21a-diag-14-bang-param-non-fbip",
                                                                                      "(newtype (Id a) i64) (def f ((u (!Id str))) -> i64 0) 1",
                                                                                      "Type error: !id is not a unique type: newtype id erases to i64, which has no unique form",
                                                                                      env
                                                                                    ),
                                                                                    [&]() -> AlVal {
                                                                                      return al_and(
                                                                                        xae_assert_err_msg(
                                                                                          "t21a-diag-15-amp-param-non-fbip",
                                                                                          "(newtype (Id a) i64) (def f ((u (&Id str))) -> i64 0) 1",
                                                                                          "Type error: &id is not a borrow type: newtype id erases to i64, which has no borrowed form",
                                                                                          env
                                                                                        ),
                                                                                        [&]() -> AlVal {
                                                                                          return al_and(
                                                                                            xae_assert_err_msg(
                                                                                              "t21a-diag-14-bang-f64-non-fbip",
                                                                                              "(newtype Price f64 amount) (def f ((p !Price)) -> i64 0) 1",
                                                                                              "Type error: !price is not a unique type: newtype price erases to f64, which has no unique form",
                                                                                              env
                                                                                            ),
                                                                                            [&]() -> AlVal {
                                                                                              return al_and(
                                                                                                xae_assert_err_msg(
                                                                                                  "t21a-diag-15-amp-f64-non-fbip",
                                                                                                  "(newtype Price f64 amount) (def f ((p &Price)) -> i64 0) 1",
                                                                                                  "Type error: &price is not a borrow type: newtype price erases to f64, which has no borrowed form",
                                                                                                  env
                                                                                                ),
                                                                                                [&]() -> AlVal {
                                                                                                  return al_and(
                                                                                                    xae_assert_err_msg(
                                                                                                      "t21a-diag-16-cycle-2",
                                                                                                      "(newtype A B) (newtype B A) 1",
                                                                                                      "newtype: cyclic newtype definition a -> b -> a",
                                                                                                      env
                                                                                                    ),
                                                                                                    [&]() -> AlVal {
                                                                                                      return al_and(
                                                                                                        xae_assert_err_msg(
                                                                                                          "t21a-diag-16-cycle-self",
                                                                                                          "(newtype A A) 1",
                                                                                                          "newtype: cyclic newtype definition a -> a",
                                                                                                          env
                                                                                                        ),
                                                                                                        [&]() -> AlVal {
                                                                                                          return al_and(
                                                                                                            xae_assert_err_msg(
                                                                                                              "t21a-diag-17-len-param-vec",
                                                                                                              "(newtype (Buf N) (vec i64 N)) 1",
                                                                                                              "newtype: length parameter n is not supported in a newtype header",
                                                                                                              env
                                                                                                            ),
                                                                                                            [&]() -> AlVal {
                                                                                                              return al_and(
                                                                                                                xae_assert_err_msg(
                                                                                                                  "t21a-diag-17-len-param-f64vec",
                                                                                                                  "(newtype (Buf N) (f64-vec N)) 1",
                                                                                                                  "newtype: length parameter n is not supported in a newtype header",
                                                                                                                  env
                                                                                                                ),
                                                                                                                [&]() -> AlVal {
                                                                                                                  return xae_assert_err_msg(
                                                                                                                    "t21a-thread-bad-head",
                                                                                                                    "(->> 1 (newtype UserId))",
                                                                                                                    "Invalid ->> step",
                                                                                                                    env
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
        }
      );
    }
  );
}

/// Part 4: trait calls on newtype receivers resolve at the static newtype like compiled code (T21A.6), although the
/// values stay erased: direct calls, generics, inherited defaults, parameterized impls, pack-dyn and ->> steps.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t21a_traits() {
  const auto env = xae_make_env();
  const auto hdr = "(newtype UserId i64) (newtype (Id a) i64)\n              (trait (W a) (w ((x a)) -> i64) (def w2 ((x a)) -> i64 (* 2 (w x))))\n              (impl (W UserId) (def w ((x UserId)) -> i64 (+ (userid-val x) 10)))\n              (impl (W i64) (def w ((x i64)) -> i64 (+ x 100)))\n              (impl ((a W)) (W (list a)) (def w ((xs (list a))) -> i64 (if (null xs) 0 (+ (w (car xs)) (w (cdr xs))))))\n              (impl ((a W)) (W (Id a)) (def w ((x (Id a))) -> i64 (+ (id-val x) 1000)))\n              (def (g (a W)) ((x a)) -> i64 (w x))\n              (def (sum-w (a W)) ((xs (list a)) (acc i64)) -> i64 (if (null xs) acc (sum-w (cdr xs) (+ acc (w (car xs))))))\n              (def via-dyn ((d (dyn W))) -> i64 (w d))\n              (struct Acct (owner UserId))\n              (type Uid UserId)\n              (def by-alias ((u Uid)) -> i64 (w u)) ";
  return al_and(
    xae_assert_run(
      "t21a-trait-newtype-receivers",
      al_cat(hdr, "(let* ((u (make-userid 7)) ((i (Id i64)) (make-id 3)))\n                    (list (w u) (w 7) (w (acct-owner (make-acct u))) (w (userid-with-val u 8)) (w2 u) (w2 7)\n                          (g u) (g 7) (sum-w (list u (make-userid 1)) 0) (sum-w (list 1) 0)\n                          (w (list u (make-userid 2))) (w (list 1)) (w2 (list u)) (w i) (via-dyn (pack-dyn W u)) (via-dyn (pack-dyn W 7))\n                          (->> u w) (->> u (w)) (by-alias u)\n                          (let ((u 5)) (w u)) (let ((w (lambda ((z i64)) -> i64 z))) (w 4))))"),
      al_list(
        int64_t{17},
        int64_t{107},
        int64_t{17},
        int64_t{18},
        int64_t{34},
        int64_t{214},
        int64_t{17},
        int64_t{107},
        int64_t{28},
        int64_t{101},
        int64_t{29},
        int64_t{101},
        int64_t{34},
        int64_t{1003},
        int64_t{17},
        int64_t{107},
        int64_t{17},
        int64_t{17},
        int64_t{17},
        int64_t{105},
        int64_t{4}
      ),
      env
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_err_msg(
          "t21a-trait-newtype-missing-impl",
          "(newtype UserId i64) (trait (W a) (w ((x a)) -> i64))\n         (impl (W i64) (def w ((x i64)) -> i64 x)) (struct Acct (owner UserId))\n         (w (acct-owner (make-acct (make-userid 7))))",
          "Type error: type userid does not implement trait w (calling trait method w)",
          env
        ),
        [&]() -> AlVal {
          return xae_assert_err_msg(
            "t21a-trait-newtype-key-marker-forged",
            "(newtype UserId i64) (trait (W a) (w ((x a)) -> i64))\n         (impl (W UserId) (def w ((x UserId)) -> i64 1)) (impl (W i64) (def w ((x i64)) -> i64 2))\n         (w (pack-dyn W 7 __xae_b_ntkey:userid))",
            "Forbidden internal compiler op in user code: __xae_b_ntkey:userid",
            env
          );
        }
      );
    }
  );
}

/// Part 5: a `pack-dyn` at a parameterized impl that binds a newtype builds its vtable from the specializations the
/// compiler monomorphizes (and checks the impl's constraints there), and a `->>` step keeps the newtype result of a
/// non-trait step and specializes a constrained generic, as compiled code does.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t21a_traits_par() {
  const auto env = xae_make_env();
  const auto hdr = "(newtype UserId i64) (newtype (Box a) i64) (trait (W a) (w ((x a)) -> i64))\n              (impl (W UserId) (def w ((x UserId)) -> i64 17)) (impl (W i64) (def w ((x i64)) -> i64 107))\n              (impl ((a W)) (W (Box a)) (def w ((x (Box a))) -> i64 (+ 1000 (box-val x))))\n              (impl ((a W)) (W (list a)) (def w ((xs (list a))) -> i64 (if (null xs) 0 (+ (w (car xs)) (w (cdr xs))))))\n              (def via-dyn ((d (dyn W))) -> i64 (w d))\n              (def to-int ((x UserId)) -> i64 (userid-val x))\n              (def (g (a W)) ((x a)) -> i64 (w x)) (def (g2 (a W)) ((k i64) (x a)) -> i64 (+ k (w x))) ";
  return al_and(
    xae_assert_run(
      "t21a-trait-newtype-pack-par-impl",
      al_cat(hdr, "(let (((b (Box UserId)) (make-box 3)) ((c (Box i64)) (make-box 4)) (u (make-userid 7)))\n                    (list (via-dyn (pack-dyn W b)) (via-dyn (pack-dyn W c)) (via-dyn (pack-dyn W (list u)))\n                          (via-dyn (pack-dyn W (list (list u) (list u u)))) (via-dyn (pack-dyn W (list b b)))\n                          (via-dyn (pack-dyn W (list 1)))))"),
      al_list(
        int64_t{1003},
        int64_t{1004},
        int64_t{17},
        int64_t{51},
        int64_t{2006},
        int64_t{107}
      ),
      env
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_run(
          "t21a-trait-newtype-thread-steps",
          al_cat(hdr, "(let ((u (make-userid 7)))\n                    (list (->> 7 make-userid w) (->> (make-userid 7) g) (->> 7 make-userid g) (->> u (g2 100))\n                          (->> 8 (userid-with-val u) w) (->> u to-int w) (->> 5 (g2 100)) (->> 7 g)))"),
          al_list(
            int64_t{17},
            int64_t{17},
            int64_t{17},
            int64_t{117},
            int64_t{17},
            int64_t{107},
            int64_t{207},
            int64_t{107}
          ),
          env
        ),
        [&]() -> AlVal {
          return xae_assert_err_msg(
            "t21a-trait-newtype-pack-par-impl-missing",
            "(newtype UserId i64) (newtype (Box a) i64) (trait (W a) (w ((x a)) -> i64))\n         (impl (W i64) (def w ((x i64)) -> i64 107)) (impl ((a W)) (W (Box a)) (def w ((x (Box a))) -> i64 1007))\n         (def via-dyn ((d (dyn W))) -> i64 (w d))\n         (let (((b (Box UserId)) (make-box 3))) (via-dyn (pack-dyn W b)))",
            "Type error: type (box userid) does not implement trait w",
            env
          );
        }
      );
    }
  );
}

/// Part 6: parameterized-impl constraints at a type mentioning a newtype are checked statically as the compiler checks
/// them (the erased value can no longer show its elements): to any depth, inline and `:where`, newtype or not, at
/// `pack-dyn`, direct and `->>` calls and constrained generic calls, with the compiler's diagnostics; instantiations
/// that satisfy them keep compiled results (W has no i64 impl, so no run-time check of erased elements may run).
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t21a_traits_cs() {
  const auto env = xae_make_env();
  const auto hdr = "(newtype UserId i64) (newtype Bad i64) (newtype (Box a) i64) (newtype (P2 a b) i64)\n              (trait (W a) (w ((x a)) -> i64)) (trait (S a) (s ((x a)) -> i64))\n              (trait (V a) (v ((x a)) -> i64)) (trait (U a) :super (V a) (u ((x a)) -> i64))\n              (impl (W UserId) (def w ((x UserId)) -> i64 17)) (impl (S i64) (def s ((x i64)) -> i64 5))\n              (impl (V UserId) (def v ((x UserId)) -> i64 1)) (impl (U UserId) (def u ((x UserId)) -> i64 2))\n              (impl ((a V)) (V (Box a)) (def v ((x (Box a))) -> i64 30))\n              (impl ((a U)) (U (Box a)) (def u ((x (Box a))) -> i64 40))\n              (impl ((a W)) (W (Box a)) (def w ((x (Box a))) -> i64 (+ 1000 (box-val x))))\n              (impl ((a W)) (W (list a)) (def w ((xs (list a))) -> i64 (if (null xs) 42 (+ (w (car xs)) (w (cdr xs))))))\n              (impl ((a W) (b S)) (W (P2 a b)) (def w ((x (P2 a b))) -> i64 77))\n              (struct (SBox a) (v a)) (impl ((a W)) (W (SBox a)) (def w ((x (SBox a))) -> i64 5))\n              (def via-dyn ((d (dyn W))) -> i64 (w d)) (def via-u ((d (dyn U))) -> i64 (+ (u d) (v d)))\n              (def (g (a W)) ((x a)) -> i64 5) (def (g2 a :where (W a)) ((x a)) -> i64 (w x)) ";
  const auto bx = "(let (((b (Box Bad)) (make-box 3)) ((bb (Box (Box Bad))) (make-box 4))) ";
  const auto nb = "does not implement trait w";
  return al_and(
    xae_assert_run(
      "t21a-trait-newtype-cs-hold",
      al_cat(hdr, "(let* ((uid (make-userid 7)) ((b (Box UserId)) (make-box 3)) ((bb (Box (Box UserId))) (make-box 4))\n                         ((p (P2 UserId i64)) (make-p2 1)) ((xs (list (list UserId))) nil)\n                         ((s2 (SBox UserId)) (make-sbox (make-userid 2))))\n                    (list (via-dyn (pack-dyn W (list uid))) (w bb) (via-dyn (pack-dyn W bb)) (via-dyn (pack-dyn W p)) (w p)\n                          (g b) (g2 b) (g2 bb) (via-dyn (pack-dyn W (list b b))) (w xs) (via-dyn (pack-dyn W xs))\n                          (via-u (pack-dyn U b)) (u b) (->> b w) (->> bb g2) (via-dyn (pack-dyn W s2)) (w s2)))"),
      al_list(
        int64_t{59},
        int64_t{1004},
        int64_t{1004},
        int64_t{77},
        int64_t{77},
        int64_t{5},
        int64_t{1003},
        int64_t{1004},
        int64_t{2048},
        int64_t{42},
        int64_t{42},
        int64_t{70},
        int64_t{40},
        int64_t{1003},
        int64_t{1004},
        int64_t{5},
        int64_t{5}
      ),
      env
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_err_msg(
          "t21a-cs-pack-nested",
          al_cat(hdr, bx, "(via-dyn (pack-dyn W bb)))"),
          al_cat("type (box (box bad)) ", nb),
          env
        ),
        [&]() -> AlVal {
          return al_and(
            xae_assert_err_msg(
              "t21a-cs-pack-list-of-box",
              al_cat(hdr, bx, "(via-dyn (pack-dyn W (list b))))"),
              al_cat("type (list (box bad)) ", nb),
              env
            ),
            [&]() -> AlVal {
              return al_and(
                xae_assert_err_msg(
                  "t21a-cs-pack-empty-nested-list",
                  al_cat(hdr, "(let (((xs (list (list Bad))) nil)) (via-dyn (pack-dyn W xs)))"),
                  al_cat("type (list (list bad)) ", nb),
                  env
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_assert_err_msg(
                      "t21a-cs-pack-where",
                      "(newtype Bad i64) (newtype (Box a) i64) (trait (W a) (w ((x a)) -> i64)) (impl (W i64) (def w ((x i64)) -> i64 7))\n         (impl (a :where (W a)) (W (Box a)) (def w ((x (Box a))) -> i64 (+ 1000 (box-val x))))\n         (def via-dyn ((d (dyn W))) -> i64 (w d)) (let (((b (Box Bad)) (make-box 3))) (via-dyn (pack-dyn W b)))",
                      al_cat("type (box bad) ", nb),
                      env
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_assert_err_msg(
                          "t21a-cs-pack-sibling-param",
                          al_cat(hdr, "(let (((p (P2 UserId str)) (make-p2 3))) (via-dyn (pack-dyn W p)))"),
                          al_cat("type (p2 userid str) ", nb),
                          env
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_assert_err_msg(
                              "t21a-cs-pack-non-newtype-arg",
                              al_cat(hdr, "(let (((c (Box str)) (make-box 3))) (via-dyn (pack-dyn W c)))"),
                              al_cat("type (box str) ", nb),
                              env
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xae_assert_err_msg(
                                  "t21a-cs-pack-struct",
                                  al_cat(hdr, "(let (((s (SBox Bad)) (make-sbox (make-bad 3)))) (via-dyn (pack-dyn W s)))"),
                                  al_cat("type (sbox bad) ", nb),
                                  env
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_assert_err_msg(
                                      "t21a-cs-call-struct",
                                      al_cat(hdr, "(let (((s (SBox Bad)) (make-sbox (make-bad 3)))) (w s))"),
                                      al_cat("type bad ", nb),
                                      env
                                    ),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xae_assert_err_msg(
                                          "t21a-cs-call-elem",
                                          al_cat(hdr, bx, "(w b))"),
                                          al_cat("type bad ", nb),
                                          env
                                        ),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xae_assert_err_msg(
                                              "t21a-cs-call-nested",
                                              al_cat(hdr, bx, "(w bb))"),
                                              al_cat("type (box bad) ", nb),
                                              env
                                            ),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xae_assert_err_msg(
                                                  "t21a-cs-step-elem",
                                                  al_cat(hdr, bx, "(->> b w))"),
                                                  al_cat("type bad ", nb),
                                                  env
                                                ),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    xae_assert_err_msg(
                                                      "t21a-cs-generic",
                                                      al_cat(hdr, bx, "(g b))"),
                                                      al_cat("type (box bad) ", nb),
                                                      env
                                                    ),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        xae_assert_err_msg(
                                                          "t21a-cs-generic-where",
                                                          al_cat(hdr, bx, "(g2 b))"),
                                                          al_cat("type (box bad) ", nb),
                                                          env
                                                        ),
                                                        [&]() -> AlVal {
                                                          return xae_assert_err_msg(
                                                            "t21a-cs-supertrait",
                                                            "(newtype UserId i64) (newtype (Box a) i64) (trait (V a) (v ((x a)) -> i64))\n         (trait (U a) :super (V a) (u ((x a)) -> i64)) (trait (Q a) (q ((x a)) -> i64))\n         (impl (V UserId) (def v ((x UserId)) -> i64 1)) (impl (U UserId) (def u ((x UserId)) -> i64 2))\n         (impl ((a Q)) (V (Box a)) (def v ((x (Box a))) -> i64 30)) (impl ((a U)) (U (Box a)) (def u ((x (Box a))) -> i64 40))\n         (let (((b (Box UserId)) (make-box 3))) (u b))",
                                                            "type (box userid) must implement supertrait v required by u",
                                                            env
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

/// Part 7 program text: `(pack-dyn W xs)` of an empty list `xs` annotated `ty`.
// local
[[nodiscard]] std::string xae_t21a_cl_pack(std::string ty) {
  return al_cat("(let (((xs ", ty, ") nil)) (via-dyn (pack-dyn W xs)))");
}

/// Part 7 program text: `body` with `b` bound to a `(Box ty)`.
// local
[[nodiscard]] std::string xae_t21a_cl_box(std::string ty, std::string body) {
  return al_cat("(let (((b (Box ", ty, ")) (make-box 3))) ", body, ")");
}

/// Part 7 program text: `body` inside an unconstrained generic over `x : (P2 UserId a)`, called at `(P2 UserId str)`.
// local
[[nodiscard]] std::string xae_t21a_cl_open(std::string body) {
  return al_cat("(def (foo a) ((x (P2 UserId a))) -> i64 ", body, ") (let (((p (P2 UserId str)) (make-p2 3))) (foo p))");
}

/// Part 7: the static checks judge every closed type as the compiler does (`fn`, option, tuple, `dyn`, `any` and the
/// bare built-in types implement no trait, so a run-time-only element check can no longer be skipped for them), and a
/// type variable of an unconstrained generic implements nothing, so no specialization is built at an open binding
/// (the compiler's diagnostics); blanket impls and constrained generics keep compiled results.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t21a_traits_closed() {
  const auto env = xae_make_env();
  const auto hdr = "(newtype UserId i64) (newtype (Box a) i64) (newtype (P2 a b) i64) (newtype (P3 a b) i64)\n              (trait (W a) (w ((x a)) -> i64)) (trait (S a) (s ((x a)) -> i64))\n              (impl (W UserId) (def w ((x UserId)) -> i64 17)) (impl (S i64) (def s ((x i64)) -> i64 5))\n              (impl ((a W)) (W (Box a)) (def w ((x (Box a))) -> i64 (+ 1000 (box-val x))))\n              (impl ((a W)) (W (list a)) (def w ((xs (list a))) -> i64 (if (null xs) 42 (+ (w (car xs)) (w (cdr xs))))))\n              (impl ((a W) (b S)) (W (P2 a b)) (def w ((x (P2 a b))) -> i64 77))\n              (impl (a b) (W (P3 a b)) (def w ((x (P3 a b))) -> i64 23))\n              (def via-dyn ((d (dyn W))) -> i64 (w d)) (def (g (a W)) ((x a)) -> i64 5) ";
  const auto nb = " does not implement trait w";
  return al_and(
    xae_assert_err_msg(
      "t21a-closed-pack-list-fn",
      al_cat(hdr, xae_t21a_cl_pack("(list (fn (UserId) i64))")),
      al_cat("type (list (fn (userid) i64))", nb),
      env
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_err_msg(
          "t21a-closed-pack-list-opt",
          al_cat(hdr, xae_t21a_cl_pack("(list (? UserId))")),
          al_cat("type (list (? userid))", nb),
          env
        ),
        [&]() -> AlVal {
          return al_and(
            xae_assert_err_msg(
              "t21a-closed-pack-list-tuple",
              al_cat(hdr, xae_t21a_cl_pack("(list (tuple UserId i64))")),
              al_cat("type (list (tuple userid i64))", nb),
              env
            ),
            [&]() -> AlVal {
              return al_and(
                xae_assert_err_msg(
                  "t21a-closed-pack-p2-fn",
                  al_cat(hdr, xae_t21a_cl_pack("(P2 UserId (fn (i64) i64))")),
                  al_cat("type (p2 userid (fn (i64) i64))", nb),
                  env
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_assert_err_msg(
                      "t21a-closed-pack-box-i64-vec",
                      al_cat(hdr, xae_t21a_cl_box("i64-vec", "(via-dyn (pack-dyn W b))")),
                      al_cat("type (box i64-vec)", nb),
                      env
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_assert_err_msg(
                          "t21a-closed-pack-box-dyn",
                          al_cat(hdr, xae_t21a_cl_box("(dyn W)", "(via-dyn (pack-dyn W b))")),
                          al_cat("type (box | dyn:w|)", nb),
                          env
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_assert_err_msg(
                              "t21a-closed-pack-box-any",
                              al_cat(hdr, xae_t21a_cl_box("any", "(via-dyn (pack-dyn W b))")),
                              al_cat("type (box any)", nb),
                              env
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xae_assert_err_msg(
                                  "t21a-closed-call-box-any",
                                  al_cat(hdr, xae_t21a_cl_box("any", "(w b)")),
                                  al_cat("type any", nb),
                                  env
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_assert_err_msg(
                                      "t21a-closed-call-box-fn",
                                      al_cat(hdr, xae_t21a_cl_box("(fn (i64) i64)", "(w b)")),
                                      al_cat("type (fn (i64) i64)", nb),
                                      env
                                    ),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xae_assert_err_msg(
                                          "t21a-closed-call-box-dyn",
                                          al_cat(hdr, xae_t21a_cl_box("(dyn S)", "(w b)")),
                                          al_cat("type  dyn:s", nb),
                                          env
                                        ),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xae_assert_err_msg(
                                              "t21a-closed-generic-box-i64-vec",
                                              al_cat(hdr, xae_t21a_cl_box("i64-vec", "(g b)")),
                                              al_cat("type (box i64-vec)", nb),
                                              env
                                            ),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xae_assert_err_msg(
                                                  "t21a-closed-open-pack",
                                                  al_cat(hdr, xae_t21a_cl_open("(via-dyn (pack-dyn W x))")),
                                                  "Type error: pack-dyn needs a statically known receiver type for trait w; annotate the operand",
                                                  env
                                                ),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    xae_assert_err_msg(
                                                      "t21a-closed-open-call",
                                                      al_cat(hdr, xae_t21a_cl_open("(w x)")),
                                                      "type a does not implement trait s",
                                                      env
                                                    ),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        xae_assert_err_msg(
                                                          "t21a-closed-open-generic",
                                                          al_cat(hdr, xae_t21a_cl_open("(g x)")),
                                                          al_cat("type (p2 userid a)", nb),
                                                          env
                                                        ),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            xae_assert_run(
                                                              "t21a-closed-hold",
                                                              al_cat(hdr, "(def (cw (a W)) ((x (Box a))) -> i64 (w x))\n                  (def (cs (b S)) ((x (P2 UserId b))) -> i64 (via-dyn (pack-dyn W x)))\n                  (def (blanket b) ((x (P3 UserId b))) -> i64 (+ (w x) (via-dyn (pack-dyn W x))))\n                  (let (((b (Box UserId)) (make-box 3)) ((p (P2 UserId i64)) (make-p2 1))\n                        ((q (P3 UserId str)) (make-p3 2)) ((r (P3 UserId any)) (make-p3 4)))\n                    (list (cw b) (cs p) (blanket q) (w r)))"),
                                                              al_list(int64_t{1003}, int64_t{77}, int64_t{46}, int64_t{23}),
                                                              env
                                                            ),
                                                            [&]() -> AlVal {
                                                              return xae_assert_run(
                                                                "t21a-closed-dyn-recv",
                                                                "(newtype UserId i64) (trait (Seq s) (:type Elem) (seq-len ((xs s)) -> i64)) (struct IntBox (v i64))\n         (impl (Seq IntBox) (:type Elem UserId) (def seq-len ((xs IntBox)) -> i64 (IntBox-v xs)))\n         (def use ((d (dyn (Seq (= (Elem) UserId))))) -> i64 (seq-len d))\n         (let ((d (pack-dyn (Seq (= (Elem) UserId)) (make-IntBox 7)))) (+ (use d) (seq-len d)))",
                                                                int64_t{14},
                                                                env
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

/// Part 8 program header: impls over `(? a)`, `(pvec a)` and a generic newtype (the compiler's constructors) beside a
/// list impl constrained by S and a blanket impl over a generic newtype pair.
// local
[[nodiscard]] std::string xae_t21a_en_hdr() {
  return "(newtype UserId i64) (newtype (Id a) i64) (newtype (P3 a b) i64)\n   (trait (W a) (w ((x a)) -> i64) (def w2 ((x a)) -> i64 (+ 1 (w x))))\n   (trait (S a) (s ((x a)) -> i64)) (trait (U a) :super (S a) (u ((x a)) -> i64))\n   (impl (W i64) (def w ((x i64)) -> i64 7)) (impl (S i64) (def s ((x i64)) -> i64 9))\n   (impl (U i64) (def u ((x i64)) -> i64 11)) (impl (W UserId) (def w ((x UserId)) -> i64 17))\n   (impl ((a S)) (W (list a)) (def w ((xs (list a))) -> i64 (len xs)))\n   (impl ((a W)) (W (? a)) (def w ((x (? a))) -> i64 (if (null x) 0 (let (((y a) x)) (+ 100 (w y))))))\n   (impl ((a W)) (W (pvec a)) (def w ((xs (pvec a))) -> i64 (+ 200 (pvec-len xs))))\n   (impl ((a W)) (W (Id a)) (def w ((x (Id a))) -> i64 (+ 300 (id-val x))))\n   (impl (a b) (W (P3 a b)) (def w ((x (P3 a b))) -> i64 23))\n   (def via ((d (dyn W))) -> i64 (w d)) ";
}

/// Part 8 header for constrained generics at erased types: its `(? a)` impl never reads its element, so only the static
/// check at the call can reject a `str` element.
// local
[[nodiscard]] std::string xae_t21a_eg_hdr() {
  return "(newtype (Id a) i64) (trait (W a) (w ((x a)) -> i64)) (impl (W i64) (def w ((x i64)) -> i64 7))\n   (impl ((a W)) (W (? a)) (def w ((x (? a))) -> i64 42))\n   (impl ((a W)) (W (Id a)) (def w ((x (Id a))) -> i64 (+ 300 (id-val x)))) (def via ((d (dyn W))) -> i64 (w d)) ";
}

/// Part 8: calls, `pack-dyn` and constrained generics at option, pvec and generic-newtype types resolve as compiled
/// code does (an inherited default included), a blanket `pack-dyn` at `(P3 UserId any)` specializes, and the bodies of
/// constrained generics and parameterized impls are checked for entailment by their bounds, all with the compiler's
/// exact diagnostics. A constrained generic called at `(? str)` or `(Id str)` is checked at the `str` it binds, and a
/// pvec never dispatches to a `vec` impl.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t21a_traits_entail() {
  const auto env = xae_make_env();
  const auto hdr = xae_t21a_en_hdr();
  const auto eg = xae_t21a_eg_hdr();
  const auto ns = "Type error: type str does not implement trait w";
  const auto np = "Type error: type pvec does not implement trait w";
  const auto pv = "(trait (W a) (w ((x a)) -> i64)) (impl (W i64) (def w ((x i64)) -> i64 7)) ";
  const auto lk = "Type error: type parameter a lacks required trait constraint s";
  return al_and(
    xae_assert_run(
      "t21a-entail-hold",
      al_cat(hdr, "(def (cg (a W)) ((x a)) -> i64 (w2 x))\n                  (def (ce (a U)) ((xs (list a))) -> i64 (+ (w xs) (via (pack-dyn W xs))))\n                  (def (cw a :where (W (list a))) ((xs (list a))) -> i64 (via (pack-dyn W xs)))\n                  (def (cf (b W)) ((x (? b))) -> i64 (+ (w x) (via (pack-dyn W x))))\n                  (def (cid (b W)) ((x (Id b))) -> i64 (+ (w x) (via (pack-dyn W x))))\n                  (def (ck (a W)) ((z (? (Id a)))) -> i64 (+ (w z) (via (pack-dyn W z))))\n                  (def (cq (b W)) ((x (? b)) (y b)) -> i64 (+ (w x) (w y) (via (pack-dyn W y))))\n                  (let (((o (? i64)) 5) ((n (? i64)) nil) ((ou (? UserId)) (make-userid 2))\n                        ((p (pvec i64)) (pvec-push (pvec-empty) 3)) ((i (Id i64)) (make-id 4)) ((r (P3 UserId any)) (make-p3 6))\n                        ((zi (? (Id i64))) (make-id 4)) ((zn (? (Id i64))) nil))\n                    (list (w o) (w n) (w2 o) (w2 n) (via (pack-dyn W o)) (via (pack-dyn W n)) (w ou) (via (pack-dyn W ou))\n                          (w p) (via (pack-dyn W p)) (w i) (w2 i) (via (pack-dyn W i)) (w r) (via (pack-dyn W r))\n                          (cg o) (cg i) (ce (list 1 2)) (cw (list 1 2 3))\n                          (cf o) (cf n) (cf ou) (cid i) (ck zi) (ck zn) (cq o 1)))"),
      al_list(
        int64_t{107},
        int64_t{0},
        int64_t{108},
        int64_t{1},
        int64_t{107},
        int64_t{0},
        int64_t{117},
        int64_t{117},
        int64_t{201},
        int64_t{201},
        int64_t{304},
        int64_t{305},
        int64_t{304},
        int64_t{23},
        int64_t{23},
        int64_t{108},
        int64_t{305},
        int64_t{4},
        int64_t{3},
        int64_t{214},
        int64_t{0},
        int64_t{234},
        int64_t{608},
        int64_t{808},
        int64_t{0},
        int64_t{121}
      ),
      env
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_err_msg(
          "t21a-opt-gen-nil",
          al_cat(eg, "(def (f (b W)) ((x (? b))) -> i64 (w x)) (let (((o (? str)) nil)) (f o))"),
          ns,
          env
        ),
        [&]() -> AlVal {
          return al_and(
            xae_assert_err_msg(
              "t21a-opt-gen-val",
              al_cat(eg, "(def (f (b W)) ((x (? b))) -> i64 (w x)) (let (((o (? str)) \"s\")) (f o))"),
              ns,
              env
            ),
            [&]() -> AlVal {
              return al_and(
                xae_assert_err_msg(
                  "t21a-opt-gen-pack",
                  al_cat(eg, "(def (f (b W)) ((x (? b))) -> i64 (via (pack-dyn W x))) (let (((o (? str)) \"s\")) (f o))"),
                  ns,
                  env
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_assert_err_msg(
                      "t21a-id-gen-call",
                      al_cat(eg, "(def (f (b W)) ((x (Id b))) -> i64 (w x)) (let (((i (Id str)) (make-id 4))) (f i))"),
                      ns,
                      env
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_assert_err_msg(
                          "t21a-id-gen-pack",
                          al_cat(eg, "(def (f (b W)) ((x (Id b))) -> i64 (via (pack-dyn W x))) (let (((i (Id str)) (make-id 4))) (f i))"),
                          ns,
                          env
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_assert_err_msg(
                              "t21a-pvec-vec",
                              al_cat(pv, "(impl ((a W)) (W (vec a)) (def w ((xs (vec a))) -> i64 (+ 10 (len xs))))\n                 (let (((p (pvec i64)) (pvec-push (pvec-empty) 3))) (w p))"),
                              np,
                              env
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xae_assert_err_msg(
                                  "t21a-pvec-none",
                                  al_cat(pv, "(let (((p (pvec i64)) (pvec-push (pvec-empty) 3))) (w p))"),
                                  np,
                                  env
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_assert_err_msg(
                                      "t21a-entail-call",
                                      al_cat(hdr, "(def (g (a W)) ((xs (list a))) -> i64 (w xs)) 1"),
                                      lk,
                                      env
                                    ),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xae_assert_err_msg(
                                          "t21a-entail-where",
                                          al_cat(hdr, "(def (g a :where (W a)) ((xs (list a))) -> i64 (w xs)) 1"),
                                          lk,
                                          env
                                        ),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xae_assert_err_msg(
                                              "t21a-entail-let",
                                              al_cat(hdr, "(def (g (a W)) ((y a)) -> i64 (let (((xs (list a)) (list y))) (w xs))) 1"),
                                              lk,
                                              env
                                            ),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xae_assert_err_msg(
                                                  "t21a-entail-step",
                                                  al_cat(hdr, "(def (g (a W)) ((xs (list a))) -> i64 (->> xs w)) 1"),
                                                  lk,
                                                  env
                                                ),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    xae_assert_err_msg(
                                                      "t21a-entail-recv",
                                                      al_cat(hdr, "(def (g (a S)) ((xs (list a))) -> i64 (w (car xs))) 1"),
                                                      "Type error: type parameter a lacks required trait constraint w",
                                                      env
                                                    ),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        xae_assert_err_msg(
                                                          "t21a-entail-nested",
                                                          al_cat(hdr, "(def (g (a W)) ((xs (list (list a)))) -> i64 (w xs)) 1"),
                                                          "Type error: type (list a) does not implement trait s",
                                                          env
                                                        ),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            xae_assert_err_msg(
                                                              "t21a-entail-generic",
                                                              al_cat(hdr, "(def (h (b S)) ((y b)) -> i64 (s y)) (def (g (a W)) ((x a)) -> i64 (h x)) 1"),
                                                              lk,
                                                              env
                                                            ),
                                                            [&]() -> AlVal {
                                                              return al_and(
                                                                xae_assert_err_msg(
                                                                  "t21a-entail-impl",
                                                                  al_cat(hdr, "(trait (V a) (v ((x a)) -> i64)) (impl (a) (V (list a)) (def v ((xs (list a))) -> i64 (w xs))) 1"),
                                                                  lk,
                                                                  env
                                                                ),
                                                                [&]() -> AlVal {
                                                                  return al_and(
                                                                    xae_assert_err_msg(
                                                                      "t21a-entail-pack",
                                                                      al_cat(hdr, "(def (g (a W)) ((xs (list a))) -> i64 (via (pack-dyn W xs))) 1"),
                                                                      "Type error: constraint (w (list a)) is not entailed in g",
                                                                      env
                                                                    ),
                                                                    [&]() -> AlVal {
                                                                      return al_and(
                                                                        xae_assert_err_msg(
                                                                          "t21a-entail-pack-impl",
                                                                          al_cat(hdr, "(trait (V a) (v ((x a)) -> i64))\n                  (impl (a) (V (list a)) (def v ((xs (list a))) -> i64 (via (pack-dyn W xs)))) 1"),
                                                                          "Type error: constraint (w (list a)) is not entailed in __xat_bimpl_v_list_v",
                                                                          env
                                                                        ),
                                                                        [&]() -> AlVal {
                                                                          return al_and(
                                                                            xae_assert_err_msg(
                                                                              "t21a-open-call",
                                                                              al_cat(hdr, "(def (f a) ((xs (list a))) -> i64 (w xs)) 1"),
                                                                              "Type error: type a does not implement trait s",
                                                                              env
                                                                            ),
                                                                            [&]() -> AlVal {
                                                                              return al_and(
                                                                                xae_assert_err_msg(
                                                                                  "t21a-opt-call",
                                                                                  al_cat(hdr, "(let (((o (? str)) nil)) (w o))"),
                                                                                  "Type error: type str does not implement trait w",
                                                                                  env
                                                                                ),
                                                                                [&]() -> AlVal {
                                                                                  return xae_assert_err_msg(
                                                                                    "t21a-opt-pack",
                                                                                    al_cat(hdr, "(let (((o (? str)) nil)) (via (pack-dyn W o)))"),
                                                                                    "Type error: type (? str) does not implement trait w",
                                                                                    env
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
            }
          );
        }
      );
    }
  );
}

/// Part 9 program header: a `(? a)` impl that never reads its element, a generic newtype, and blanket impls over
/// `pair` and a generic struct whose method dispatches on both fields.
// local
[[nodiscard]] std::string xae_t21a_mx_hdr() {
  return "(newtype (Id a) i64) (struct (P2 a b) (l a) (r b))\n   (trait (W a) (w ((x a)) -> i64)) (impl (W i64) (def w ((x i64)) -> i64 7))\n   (impl ((a W)) (W (? a)) (def w ((x (? a))) -> i64 42))\n   (impl ((a W)) (W (Id a)) (def w ((x (Id a))) -> i64 (+ 300 (id-val x))))\n   (impl ((a W) (b W)) (W (pair a b)) (def w ((p (pair a b))) -> i64 555))\n   (impl ((a W) (b W)) (W (P2 a b)) (def w ((p (P2 a b))) -> i64 (+ (w (P2-l p)) (w (P2-r p)))))\n   (def via ((d (dyn W))) -> i64 (w d))\n   (def (fp (a W) (b W)) ((x (pair (Id a) b))) -> i64 (via (pack-dyn W x)))\n   (def (fq (a W) (b W) c) ((x (pair (Id a) b)) (y c)) -> i64 (via (pack-dyn W x)))\n   (def (fm (a W) (b W)) ((x (P2 (Id a) b))) -> i64 (via (pack-dyn W x)))\n   (def (fo (a W) (b W)) ((x (P2 (? a) b))) -> i64 (via (pack-dyn W x)))\n   (def (fx (a W) c) ((x (? a)) (y c)) -> i64 (+ (w x) (via (pack-dyn W x))))\n   (def (fi (a W) c) ((x (Id a)) (y c)) -> i64 (+ (w x) (via (pack-dyn W x))))\n   (def (fv (b W)) ((x (? b))) -> i64 (w x)) (def (fvp (b W)) ((x (? b))) -> i64 (via (pack-dyn W x)))\n   (def (fd (b W)) ((x (Id b))) -> i64 (w x)) (def (fdp (b W)) ((x (Id b))) -> i64 (via (pack-dyn W x)))\n   (def (fy (b W)) ((x (? b)) (y b)) -> i64 (w y)) ";
}

/// Part 9: a constrained generic's binding is matched argument by argument, so an argument of unknown type (a `vec`
/// literal) leaves the others checked; an `any` argument binds `any`, so `(? any)`, `(Id any)` and `(pair (Id i64) any)`
/// are rejected as compiled code rejects them; a `pack-dyn` at `(pair (Id a) b)` inside a template keeps the run-time
/// element check of `b` while its erased element still dispatches at `(Id a)`; and a specialization at one erased and
/// one plain type keeps the plain parameter's constraint.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t21a_traits_bind() {
  const auto env = xae_make_env();
  const auto mx = xae_t21a_mx_hdr();
  const auto ns = "Type error: type str does not implement trait w";
  const auto na = "Type error: type any does not implement trait w";
  return al_and(
    xae_assert_run(
      "t21a-bind-hold",
      al_cat(mx, "(let (((p (pair (Id i64) i64)) (cons (make-id 1) 2)) ((q (P2 (Id i64) i64)) (make-p2 (make-id 1) 2))\n                       ((r (P2 (? i64) i64)) (make-p2 nil 2)) ((o (? i64)) 5) ((n (? i64)) nil) ((z any) 5))\n                   (list (fp p) (fp (cons (make-id 3) 4)) (fq p (vec 1 2)) (fm q) (fo r) (fx o (vec 1 2)) (fx n (vec 3))\n                         (fi (make-id 2) (vec 1)) (fy n z)))"),
      al_list(
        int64_t{555},
        int64_t{555},
        int64_t{555},
        int64_t{308},
        int64_t{49},
        int64_t{84},
        int64_t{84},
        int64_t{604},
        int64_t{7}
      ),
      env
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_err_msg(
          "t21a-part-opt-call",
          al_cat(mx, "(def (g (a W) c) ((x (? a)) (y c)) -> i64 (w x)) (let (((o (? str)) nil)) (g o (vec 1 2)))"),
          ns,
          env
        ),
        [&]() -> AlVal {
          return al_and(
            xae_assert_err_msg(
              "t21a-part-opt-pack",
              al_cat(mx, "(def (g (a W) c) ((x (? a)) (y c)) -> i64 (via (pack-dyn W x))) (let (((o (? str)) nil)) (g o (vec 1 2)))"),
              ns,
              env
            ),
            [&]() -> AlVal {
              return al_and(
                xae_assert_err_msg(
                  "t21a-part-id-call",
                  al_cat(mx, "(def (g (a W) c) ((x (Id a)) (y c)) -> i64 (w x)) (let (((i (Id str)) (make-id 4))) (g i (vec 1 2)))"),
                  ns,
                  env
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_assert_err_msg(
                      "t21a-part-id-pack",
                      al_cat(mx, "(let (((i (Id str)) (make-id 4))) (fi i (vec 1 2)))"),
                      ns,
                      env
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_assert_err_msg(
                          "t21a-part-pair-str",
                          al_cat(mx, "(let (((p (pair (Id i64) str)) (cons (make-id 1) \"s\"))) (fq p (vec 1 2)))"),
                          ns,
                          env
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_assert_err_msg(
                              "t21a-any-opt-val",
                              al_cat(mx, "(let (((o (? any)) \"s\")) (fv o))"),
                              na,
                              env
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xae_assert_err_msg(
                                  "t21a-any-opt-nil",
                                  al_cat(mx, "(let (((o (? any)) nil)) (fv o))"),
                                  na,
                                  env
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_assert_err_msg(
                                      "t21a-any-opt-pack",
                                      al_cat(mx, "(let (((o (? any)) nil)) (fvp o))"),
                                      na,
                                      env
                                    ),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xae_assert_err_msg(
                                          "t21a-any-id-call",
                                          al_cat(mx, "(let (((i (Id any)) (make-id 4))) (fd i))"),
                                          na,
                                          env
                                        ),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xae_assert_err_msg(
                                              "t21a-any-id-pack",
                                              al_cat(mx, "(let (((i (Id any)) (make-id 4))) (fdp i))"),
                                              na,
                                              env
                                            ),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xae_assert_err_msg(
                                                  "t21a-any-pair",
                                                  al_cat(mx, "(let (((p (pair (Id i64) any)) (cons (make-id 1) \"s\"))) (fp p))"),
                                                  na,
                                                  env
                                                ),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    xae_assert_err_msg(
                                                      "t21a-any-then-i64",
                                                      al_cat(mx, "(let (((o (? any)) nil)) (fy o 5))"),
                                                      na,
                                                      env
                                                    ),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        xae_assert_err_msg(
                                                          "t21a-mixed-pack-rt",
                                                          al_cat(mx, "(fp (cons (make-id 1) \"s\"))"),
                                                          al_cat(ns, " (required by type parameter b of impl w for pair)"),
                                                          env
                                                        ),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            xae_assert_err_msg(
                                                              "t21a-mixed-struct-rt",
                                                              al_cat(mx, "(fm (make-p2 (make-id 1) \"s\"))"),
                                                              al_cat(ns, " (required by type parameter b of impl w for p2)"),
                                                              env
                                                            ),
                                                            [&]() -> AlVal {
                                                              return al_and(
                                                                xae_assert_run(
                                                                  "t21a-bind-capture",
                                                                  "(trait (W a) (w ((x a)) -> i64)) (impl (W i64) (def w ((x i64)) -> i64 7))\n         (impl ((a W)) (W (? a)) (def w ((x (? a))) -> i64 (if (null x) 0 (let (((y a) x)) (+ 100 (w y))))))\n         (struct (P2 a b) (l a) (r b))\n         (impl ((a W) (b W)) (W (P2 a b)) (def w ((p (P2 a b))) -> i64 (+ (w (P2-l p)) (w (P2-r p)))))\n         (def via ((d (dyn W))) -> i64 (w d)) (def (co (a W) (b W)) ((x (P2 (? a) b))) -> i64 (via (pack-dyn W x)))\n         (let (((qn (P2 (? i64) i64)) (make-p2 nil 2)) ((q5 (P2 (? i64) i64)) (make-p2 5 2))) (list (co qn) (co q5)))",
                                                                  al_list(int64_t{7}, int64_t{114}),
                                                                  env
                                                                ),
                                                                [&]() -> AlVal {
                                                                  return xae_assert_run(
                                                                    "t21a-bind-two-param",
                                                                    "(newtype UserId i64) (newtype (Id a) i64) (trait (W a) (w ((x a)) -> i64))\n         (impl (W i64) (def w ((x i64)) -> i64 17)) (impl (W UserId) (def w ((x UserId)) -> i64 100))\n         (impl ((a W)) (W (Id a)) (def w ((x (Id a))) -> i64 (+ 900 (w (make-userid 0)))))\n         (impl ((a W)) (W (? a)) (def w ((x (? a))) -> i64 (if (null x) 0 (let (((y a) x)) (+ 1000 (w y))))))\n         (def (f (a W) (b W)) ((x a) (y b)) -> i64 (+ (w x) (w y))) (def (g (a W) c) ((x a) (z c)) -> i64 (w x))\n         (let (((u UserId) (make-userid 1)) ((iu (Id UserId)) (make-id 2)) ((ou (? UserId)) (make-userid 3)) ((z any) 5))\n           (list (f u 5) (f iu 5) (f ou 5) (f 5 u) (f ou iu) (g u z)))",
                                                                    al_list(
                                                                      int64_t{117},
                                                                      int64_t{1017},
                                                                      int64_t{1117},
                                                                      int64_t{117},
                                                                      int64_t{2100},
                                                                      int64_t{100}
                                                                    ),
                                                                    env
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

/// Part 10: a type parameter keeps the first type that reaches it, and a later argument type consistent with it when
/// either mentions `any` (`any` and `(? any)` matching anything) keeps the binding complete, as compiled code infers
/// it: `(fc u y 2)` with `y : any`, the other orders and `(? c)` over `c := any` specialize at `UserId` (100), and one
/// argument over the same parameter twice, such as `(P2 (? any) i64)` at `(P2 (? a) a)`, keeps `a` bound to `any`,
/// which implements no trait.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t21a_traits_anyb() {
  const auto env = xae_make_env();
  const auto mx = xae_t21a_mx_hdr();
  const auto na = "Type error: type any does not implement trait w";
  return al_and(
    xae_assert_run(
      "t21a-anyb-hold",
      "(newtype UserId i64) (struct (P2 a b) (l a) (r b)) (trait (W a) (w ((x a)) -> i64))\n         (impl (W i64) (def w ((x i64)) -> i64 7)) (impl (W UserId) (def w ((x UserId)) -> i64 100))\n         (def (fc (a W) c) ((x a) (y c) (z c)) -> i64 (w x)) (def (fp (a W) c) ((x a) (y (P2 c c))) -> i64 (w x))\n         (def (fq (a W) c) ((x a) (y c) (z (? c))) -> i64 (w x)) (def (fo (a W) c) ((x a) (y (P2 c (? c)))) -> i64 (w x))\n         (let (((u UserId) (make-userid 1)) ((y any) 1) ((pa (P2 any i64)) (make-p2 1 2)) ((oa (? any)) nil)\n               ((oi (? i64)) nil) ((pb (P2 i64 any)) (make-p2 1 2)) ((ps (P2 (? any) i64)) (make-p2 nil 2)))\n           (list (fc u y 2) (fp u pa) (fc u 1 y) (fp u pb) (fc u oa oi) (fc u oi oa) (fc u oa 2) (fc u 2 oa) (fp u ps)\n                 (fq u y 6) (fo u pa)))",
      al_list(
        int64_t{100},
        int64_t{100},
        int64_t{100},
        int64_t{100},
        int64_t{100},
        int64_t{100},
        int64_t{100},
        int64_t{100},
        int64_t{100},
        int64_t{100},
        int64_t{100}
      ),
      env
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_run(
          "t21a-anyb-opt-hold",
          al_cat(mx, "(def (ga (a W)) ((x a) (y a)) -> i64 (w y)) (def (gp (a W)) ((x (P2 a a))) -> i64 (w (P2-l x)))\n                 (def (gr (a W)) ((x (P2 a (? a)))) -> i64 (w (P2-r x)))\n                 (let (((oi (? i64)) nil) ((oa (? any)) nil) ((q (P2 (Id i64) (Id any))) (make-p2 (make-id 1) (make-id 2)))\n                       ((r (P2 i64 (? any))) (make-p2 5 nil)))\n                   (list (ga oi oa) (gp q) (gr r)))"),
          al_list(int64_t{42}, int64_t{301}, int64_t{42}),
          env
        ),
        [&]() -> AlVal {
          return al_and(
            xae_assert_err_msg(
              "t21a-anyb-opt-call",
              al_cat(mx, "(def (g (a W)) ((x (P2 (? a) a))) -> i64 (w (P2-l x))) (let (((p (P2 (? any) i64)) (make-p2 nil 5))) (g p))"),
              na,
              env
            ),
            [&]() -> AlVal {
              return al_and(
                xae_assert_err_msg(
                  "t21a-anyb-opt-pack",
                  al_cat(mx, "(def (g (a W)) ((x (P2 (? a) a))) -> i64 (via (pack-dyn W x)))\n                 (let (((p (P2 (? any) i64)) (make-p2 nil 5))) (g p))"),
                  na,
                  env
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_assert_err_msg(
                      "t21a-anyb-id-pack",
                      al_cat(mx, "(def (g (a W)) ((x (P2 (Id a) a))) -> i64 (via (pack-dyn W x)))\n                 (let (((p (P2 (Id any) i64)) (make-p2 (make-id 1) 5))) (g p))"),
                      na,
                      env
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_assert_err_msg(
                          "t21a-anyb-pair-pack",
                          al_cat(mx, "(def (g (a W)) ((x (pair (? a) a))) -> i64 (via (pack-dyn W x))) (let (((p (pair (? any) i64)) (cons nil 5))) (g p))"),
                          na,
                          env
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_assert_err_msg(
                              "t21a-anyb-any-opt",
                              al_cat(mx, "(def (g (a W)) ((x (P2 a (? a)))) -> i64 (w (P2-r x))) (let (((p (P2 any (? i64))) (make-p2 5 nil))) (g p))"),
                              na,
                              env
                            ),
                            [&]() -> AlVal {
                              return xae_assert_err_msg(
                                "t21a-anyb-id-any",
                                al_cat(mx, "(def (g (a W)) ((x (P2 a a))) -> i64 (w (P2-l x)))\n                 (let (((p (P2 (Id any) (Id i64))) (make-p2 (make-id 1) (make-id 2)))) (g p))"),
                                "Type error: type (id any) does not implement trait w",
                                env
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

/// Part 11: newtype static trait dispatch & pack-dyn through cond/match/if-some/when-some/if-match/when-match.
// local
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t21a_traits_ctrl() {
  const auto env = xae_make_env();
  const auto hdr = "(newtype Meter i64)\n              (trait (ShowX a) (sx ((x a)) -> str))\n              (impl (ShowX i64) (def sx ((x i64)) -> str (cat \"i:\" (str x))))\n              (impl (ShowX Meter) (def sx ((x Meter)) -> str (cat \"m:\" (str (meter-val x)))))\n              (data BoxM (BM (v Meter)))\n              (data (GBox a) (GB (v a)))\n              (def call-s ((d (dyn ShowX))) -> str (sx d)) ";
  return al_and(
    xae_assert_run(
      "t21a-ctrl-newtype-dispatch",
      al_cat(hdr, "(def f-cond ((b bool) (m1 Meter) (m2 Meter)) -> str (sx (cond (b m1) (t m2))))\n                  (def f-is ((x (? Meter))) -> str (if-some (m x) (sx m) \"none\"))\n                  (def f-ws ((x (? Meter))) -> (? str) (when-some (m x) (sx m)))\n                  (def f-im ((b BoxM)) -> str (if-match (BM m) b (sx m) \"none\"))\n                  (def f-wm ((b BoxM)) -> (? str) (when-match (BM m) b (sx m)))\n                  (def f-ma ((b BoxM)) -> str (match b ((BM m) (sx m))))\n                  (def f-mg ((b (GBox Meter))) -> str (match b ((GB m) (sx m))))\n                  (def f-me ((k i64) (m1 Meter) (m2 Meter)) -> str (sx (match k (1 m1) (_ m2))))\n                  (def f-pd-c ((b bool) (m1 Meter) (m2 Meter)) -> str (call-s (pack-dyn ShowX (cond (b m1) (t m2)))))\n                  (def f-pd-m ((k i64) (m1 Meter) (m2 Meter)) -> str (call-s (pack-dyn ShowX (match k (1 m1) (_ m2)))))\n                  (let ((m5 (make-meter 5)) (m6 (make-meter 6)))\n                    (list (f-cond t m5 m6) (f-is nil) (f-is m5) (f-ws nil) (f-ws m5)\n                          (f-im (BM m5)) (f-wm (BM m5)) (f-ma (BM m5)) (f-mg (GB m5))\n                          (f-me 1 m5 m6) (f-pd-c t m5 m6) (f-pd-m 2 m5 m6)))"),
      al_list(
        "m:5",
        "none",
        "m:5",
        nullptr,
        "m:5",
        "m:5",
        "m:5",
        "m:5",
        "m:5",
        "m:5",
        "m:5",
        "m:6"
      ),
      env
    ),
    [&]() -> AlVal {
      return xae_assert_err_msg(
        "t21a-ctrl-match-opt-no-narrow",
        al_cat(hdr, "(def f ((x (? Meter))) -> str (match x (nil \"none\") (m (sx m)))) (f (make-meter 5))"),
        "Type error: type (? meter) does not implement trait showx",
        env
      );
    }
  );
}

/// Suite 23: Wave-T21 Pillar A compiler-native nominal newtypes.
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t21a() {
  return al_and(
    xae_test_t21a_core(),
    [&]() -> AlVal {
      return al_and(
        xae_test_t21a_guards_and_contracts(),
        [&]() -> AlVal {
          return al_and(
            xae_test_t21a_diagnostics(),
            [&]() -> AlVal {
              return al_and(
                xae_test_t21a_traits(),
                [&]() -> AlVal {
                  return al_and(
                    xae_test_t21a_traits_par(),
                    [&]() -> AlVal {
                      return al_and(
                        xae_test_t21a_traits_cs(),
                        [&]() -> AlVal {
                          return al_and(
                            xae_test_t21a_traits_closed(),
                            [&]() -> AlVal {
                              return al_and(
                                xae_test_t21a_traits_entail(),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_test_t21a_traits_bind(),
                                    [&]() -> AlVal {
                                      return al_and(xae_test_t21a_traits_anyb(), [&]() -> AlVal { return xae_test_t21a_traits_ctrl(); });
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
}

