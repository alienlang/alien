// [Alien pure view (cpp) | 8 fns, 0 structs | 8 effectful]

#include <any>
#include <cstddef>
#include <cstdint>
#include <functional>
#include <memory>
#include <optional>
#include <stdexcept>
#include <string>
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

[[nodiscard]] AlVal xae_test_t18_contract_examples();
[[nodiscard]] AlVal xae_test_t18_record_semantics();
[[nodiscard]] AlVal xae_test_t18_type_patterns();
[[nodiscard]] AlVal xae_test_t18_typed_matches();
[[nodiscard]] AlVal xae_test_t18_binding_forms();
[[nodiscard]] AlVal xae_test_t18_diagnostics_a();
[[nodiscard]] AlVal xae_test_t18_diagnostics_b();

/// Suite 20: Wave-T18 Pillar A reference-evaluator verification tests.
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t18() {
  return al_and(
    xae_test_t18_contract_examples(),
    [&]() -> AlVal {
      return al_and(
        xae_test_t18_record_semantics(),
        [&]() -> AlVal {
          return al_and(
            xae_test_t18_type_patterns(),
            [&]() -> AlVal {
              return al_and(
                xae_test_t18_typed_matches(),
                [&]() -> AlVal {
                  return al_and(
                    xae_test_t18_binding_forms(),
                    [&]() -> AlVal {
                      return al_and(
                        xae_test_t18_diagnostics_a(),
                        [&]() -> AlVal {
                          return xae_test_t18_diagnostics_b();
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

/// Suite 20 part 1: all Contract Section 7 worked examples (exact values and Match failure cases).
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t18_contract_examples() {
  return al_and(
    xae_assert_run(
      "t18-contract-route",
      "(type Req (record (:method str) (:path str) (:timeout :opt i64)))\n       (def route ((q Req)) -> i64\n         (match q\n           ((record (:method \"GET\") (:path p) (:timeout :opt tmo 5000)) (+ (len p) tmo))\n           ((record (:method m) (:path _) (:timeout :opt _)) (len m))))\n       (list (route (map ':method \"GET\" ':path \"/ab\"))\n             (route (map ':method \"GET\" ':path \"/ab\" ':timeout 7))\n             (route (map ':method \"POST\" ':path \"/\")))",
      al_list(int64_t{5003}, int64_t{10}, int64_t{4}),
      xae_make_env()
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_run(
          "t18-contract-describe-vals",
          "(def describe (v)\n         (match v\n           (nil 0)\n           ((: n i64) n)\n           ((: s str) (len s))\n           ((record (:path p) &open) (len p))))\n       (list (describe nil)\n             (describe 7)\n             (describe \"abc\")\n             (describe (map ':path \"xy\" ':z 1)))",
          al_list(int64_t{0}, int64_t{7}, int64_t{3}, int64_t{2}),
          xae_make_env()
        ),
        [&]() -> AlVal {
          return al_and(
            xae_assert_err_msg(
              "t18-contract-describe-sym-fail",
              "(def describe (v)\n         (match v\n           (nil 0)\n           ((: n i64) n)\n           ((: s str) (len s))\n           ((record (:path p) &open) (len p))))\n       (describe 'q)",
              "Match failure",
              xae_make_env()
            ),
            [&]() -> AlVal {
              return al_and(
                xae_assert_err_msg(
                  "t18-contract-describe-bigint-fail",
                  "(def describe (v)\n         (match v\n           (nil 0)\n           ((: n i64) n)\n           ((: s str) (len s))\n           ((record (:path p) &open) (len p))))\n       (describe (* 1152921504606846976 4))",
                  "Match failure",
                  xae_make_env()
                ),
                [&]() -> AlVal {
                  return xae_assert_run(
                    "t18-contract-f-g-h",
                    "(def f (v) (match v ((record (:a x)) x) (_ 'no)))\n       (def g (v) (if-match (record (:a (: x i64)) &open) v (* x 2) -1))\n       (def h (a b) (if-some ((x a) (y (+ x b))) (list x y) 'none))\n       (list (f (map ':a 1))\n             (f (map ':a 1 ':b 2))\n             (f (map ':a nil))\n             (f (map))\n             (g (map ':a 4 ':q 0))\n             (g (map ':a \"s\"))\n             (h 1 2)\n             (h nil 2))",
                    al_list(
                      int64_t{1},
                      al_sym("no"),
                      nullptr,
                      al_sym("no"),
                      int64_t{8},
                      int64_t{-1},
                      al_list(int64_t{1}, int64_t{3}),
                      al_sym("none")
                    ),
                    xae_make_env()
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

/// Suite 20 part 2: record pattern puns, closed/open, present-nil vs absent, two-phase defaults, and enclosing scope.
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t18_record_semantics() {
  return al_and(
    xae_assert_run(
      "t18-rec-puns-open-empty",
      "(def r1 (v)\n         (match v\n           ((record) 'empty)\n           ((record (:host) (:port :opt port 80)) (list host port))\n           ((record (:host) &open) (list 'open host))\n           ((record &open) 'any-map)\n           (_ 'not-map)))\n       (list (r1 (map))\n             (r1 (map ':host \"a\"))\n             (r1 (map ':host \"a\" ':port 443))\n             (r1 (map ':host \"a\" ':port nil))\n             (r1 (map ':host \"a\" ':extra 1))\n             (r1 (map ':z 9))\n             (r1 42))",
      al_list(
        al_sym("empty"),
        al_list("a", int64_t{80}),
        al_list("a", int64_t{443}),
        al_list("a", nullptr),
        al_list(al_sym("open"), "a"),
        al_sym("any-map"),
        al_sym("not-map")
      ),
      xae_make_env()
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_run(
          "t18-rec-opt-subpat-absent-nil",
          "(def r2 (v)\n         (match v\n           ((record (:k :opt nil)) 'nil-or-absent)\n           ((record (:k :opt x)) (list 'val x))\n           (_ 'other)))\n       (list (r2 (map)) (r2 (map ':k nil)) (r2 (map ':k 5)) (r2 (map ':k 5 ':b 1)))",
          al_list(
            al_sym("nil-or-absent"),
            al_sym("nil-or-absent"),
            al_list(al_sym("val"), int64_t{5}),
            al_sym("other")
          ),
          xae_make_env()
        ),
        [&]() -> AlVal {
          return al_and(
            xae_assert_run(
              "t18-rec-two-phase-no-premature-dflt",
              "(def r3 (v)\n         (match v\n           ((record (:a (record (:x :opt x (error \"should-not-run\")))) (:b \"ok\")) x)\n           ((record (:a _) (:b s)) s)\n           (_ 'miss)))\n       (list (r3 (map ':a (map) ':b \"no\"))\n             (r3 (map ':a (map ':x 9) ':b \"ok\")))",
              al_list("no", int64_t{9}),
              xae_make_env()
            ),
            [&]() -> AlVal {
              return al_and(
                xae_assert_err_msg(
                  "t18-rec-trapping-dflt-propagates",
                  "(match (map ':a 1)\n         ((record (:a x) (:b :opt y (error \"boom-dflt\"))) (list x y))\n         (_ 'fallback))",
                  "boom-dflt",
                  xae_make_env()
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_assert_err_msg(
                      "t18-rec-wildcard-dflt-still-runs",
                      "(match (map ':a 1)\n         ((record (:a _) (:b :opt _ (error \"wild-dflt\"))) 'ok)\n         (_ 'fallback))",
                      "wild-dflt",
                      xae_make_env()
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_assert_run(
                          "t18-rec-dflt-enclosing-scope",
                          "(let ((a 100))\n         (match (map ':a 1)\n           ((record (:a a) (:b :opt b (+ a 5))) (list a b))\n           (_ 'no)))",
                          al_list(int64_t{1}, int64_t{105}),
                          xae_make_env()
                        ),
                        [&]() -> AlVal {
                          return xae_assert_run(
                            "t18-rec-when-guard-fallthrough-and-nested-or",
                            "(def r4 (v)\n         (match v\n           ((record (:a x) (:b :opt y 10)) :when (> (+ x y) 20) (list 'big x y))\n           ((or (record (:a x) &open) (cons x _)) (list 'small x))\n           (_ 'none)))\n       (list (r4 (map ':a 5))\n             (r4 (map ':a 15))\n             (r4 (cons 7 nil)))",
                            al_list(
                              al_list(al_sym("small"), int64_t{5}),
                              al_list(al_sym("big"), int64_t{15}, int64_t{10}),
                              al_list(al_sym("small"), int64_t{7})
                            ),
                            xae_make_env()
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

/// Suite 20 part 3: type patterns (: p T) across all Contract Section 3 types, strict bool, aliases, structs, ADTs.
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t18_type_patterns() {
  return al_and(
    xae_assert_run(
      "t18-ty-scalars-and-strict-bool",
      "(def ty1 (v)\n         (match v\n           ((: b bool) (list 'bool b))\n           ((: n i64) (list 'i64 n))\n           ((: bi int) (list 'big (> bi 0)))\n           ((: f f64) (list 'f64 f))\n           ((: s str) (list 'str s))\n           ((: q 'ok) 'lit-ok)\n           ((: y sym) (list 'sym y))\n           (_ 'other)))\n       (list (ty1 t) (ty1 nil) (ty1 42)\n             (ty1 (* 1152921504606846976 2))\n             (ty1 1.5) (ty1 \"hi\") (ty1 'ok) (ty1 'foo) (ty1 ':kw))",
      al_list(
        al_list(al_sym("bool"), true),
        al_list(al_sym("bool"), nullptr),
        al_list(al_sym("i64"), int64_t{42}),
        al_list(al_sym("big"), true),
        al_list(al_sym("f64"), 1.5),
        al_list(al_sym("str"), "hi"),
        al_sym("lit-ok"),
        al_list(al_sym("sym"), al_sym("foo")),
        al_list(al_sym("sym"), al_sym(":kw"))
      ),
      xae_make_env()
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_run(
          "t18-ty-strict-bool-inside-opt-or-record",
          "(def bcheck (v)\n         (match v\n           ((: x (record (:flag bool))) (list 'rec-bool (get x ':flag)))\n           ((: x (or bool str)) (list 'or-bs x))\n           ((: x (? bool)) (list 'opt-b x))\n           (_ 'not-bool)))\n       (list (bcheck (map ':flag t))\n             (bcheck (map ':flag nil))\n             (bcheck (map ':flag 1))\n             (bcheck 1)\n             (bcheck \"ok\")\n             (bcheck t)\n             (bcheck nil))",
          al_list(
            al_list(al_sym("rec-bool"), true),
            al_list(al_sym("rec-bool"), nullptr),
            al_sym("not-bool"),
            al_sym("not-bool"),
            al_list(al_sym("or-bs"), "ok"),
            al_list(al_sym("or-bs"), true),
            al_list(al_sym("or-bs"), nullptr)
          ),
          xae_make_env()
        ),
        [&]() -> AlVal {
          return al_and(
            xae_assert_run(
              "t18-ty-sym-rejects-nil-and-containers",
              "(def ccheck (v)\n         (match v\n           ((: _ nil) 'is-nil)\n           ((: s sym) (list 'sym s))\n           ((: xs (list i64)) (list 'list (len xs)))\n           ((: vv (vec i64)) (list 'vec (len vv)))\n           ((: m (map sym i64)) (list 'map (len m)))\n           ((: iv i64-vec) (list 'i64v (i64-vec-len iv)))\n           ((: f fn) 'is-fn)\n           ((: _ any) 'any)))\n       (list (ccheck nil) (ccheck t) (ccheck '(\"not-i64\"))\n             (ccheck #(\"not-i64\")) (ccheck (map \"k\" \"v\"))\n             (ccheck (i64-vec-from-list '(1 2 3)))\n             (ccheck (lambda (x) x))\n             (ccheck 99))",
              al_list(
                al_sym("is-nil"),
                al_list(al_sym("sym"), true),
                al_list(al_sym("list"), int64_t{1}),
                al_list(al_sym("vec"), int64_t{1}),
                al_list(al_sym("map"), int64_t{1}),
                al_list(al_sym("i64v"), int64_t{3}),
                al_sym("is-fn"),
                al_sym("any")
              ),
              xae_make_env()
            ),
            [&]() -> AlVal {
              return xae_assert_run(
                "t18-ty-struct-adt-alias-and-nested",
                "(struct Pt (x i64) (y i64))\n       (data Sh (Ci (r i64)) (Sq (s i64)))\n       (type Cfg (record (:k str) (:n :opt i64)))\n       (def scheck (v)\n         (match v\n           ((: (Pt x y) Pt) (+ x y))\n           ((: s Sh) (match s ((Ci r) (* r 10)) ((Sq a) (* a 100))))\n           ((: (record (:k k) (:n :opt n 3)) Cfg) (+ (len k) n))\n           ((: x (or i64 str)) (if (stringp x) (len x) x))\n           (_ -1)))\n       (list (scheck (make-Pt 2 5))\n             (scheck (Ci 3))\n             (scheck (Sq 4))\n             (scheck (map ':k \"ab\"))\n             (scheck (map ':k \"ab\" ':n 10))\n             (scheck (map ':k \"ab\" ':n \"bad\"))\n             (scheck (map ':k \"ab\" ':extra 1))\n             (scheck 8)\n             (scheck \"hello\"))",
                al_list(
                  int64_t{7},
                  int64_t{30},
                  int64_t{400},
                  int64_t{5},
                  int64_t{12},
                  int64_t{-1},
                  int64_t{-1},
                  int64_t{8},
                  int64_t{5}
                ),
                xae_make_env()
              );
            }
          );
        }
      );
    }
  );
}

/// Suite 20 part 4: typed matches (nil beside ADT, multi-ADT variants, literal t, untyped fallback preserved).
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t18_typed_matches() {
  return al_and(
    xae_assert_run(
      "t18-typed-nil-beside-adt",
      "(data Opt (Some (v i64)) (None))\n       (def unopt (x)\n         (match x\n           (nil -1)\n           (None 0)\n           ((Some v) v)))\n       (list (unopt nil) (unopt (None)) (unopt (Some 42)))",
      al_list(int64_t{-1}, int64_t{0}, int64_t{42}),
      xae_make_env()
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_err_msg(
          "t18-typed-nil-beside-adt-fallthrough",
          "(data Opt (Some (v i64)) (None))\n       (match \"bad\"\n         (nil -1)\n         ((Some v) v))",
          "Match failure",
          xae_make_env()
        ),
        [&]() -> AlVal {
          return al_and(
            xae_assert_run(
              "t18-typed-multi-adt-variants",
              "(data A (A1 (x i64)) (A2))\n       (data B (B1 (y str)) (B2))\n       (def mix (v)\n         (match v\n           ((A1 x) x)\n           (A2 0)\n           ((B1 y) (len y))\n           (B2 -2)))\n       (list (mix (A1 9)) (mix (A2)) (mix (B1 \"abc\")) (mix (B2)))",
              al_list(int64_t{9}, int64_t{0}, int64_t{3}, int64_t{-2}),
              xae_make_env()
            ),
            [&]() -> AlVal {
              return al_and(
                xae_assert_err_msg(
                  "t18-typed-multi-adt-fallthrough",
                  "(data A (A1 (x i64)))\n       (data B (B1 (y i64)))\n       (match 123 ((A1 x) x) ((B1 y) y))",
                  "Match failure",
                  xae_make_env()
                ),
                [&]() -> AlVal {
                  return xae_assert_run(
                    "t18-typed-literal-t-not-wildcard-and-untyped-nil",
                    "(def t1 (v)\n         (match v\n           (t 'was-true)\n           ((: n i64) n)\n           (_ 'other)))\n       (def untyped (v) (match v (1 'one) (2 'two)))\n       (list (t1 t) (t1 5) (t1 \"x\") (untyped 99))",
                    al_list(al_sym("was-true"), int64_t{5}, al_sym("other"), nullptr),
                    xae_make_env()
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

/// Suite 20 part 5: if-some, when-some, if-match, when-match, modules, macros, and reserved-name checks.
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t18_binding_forms() {
  return al_and(
    xae_assert_run(
      "t18-if-some-and-when-some",
      "(def f1 (a) (if-some (x a) (+ x 1) 0))\n       (def f2 (a) (if-some (x a) (+ x 1)))\n       (def f3 (a b) (if-some ((x a) ((y i64) (if b (+ x b) nil))) (+ x y) -1))\n       (def f4 (a) (when-some (x a) (+ x 10) (* x 2)))\n       (def f5 (a b) (when-some ((x a) (y (+ x b))) (list x y)))\n       (list (f1 5) (f1 nil) (f2 5) (f2 nil)\n             (f3 3 4) (f3 3 nil) (f3 nil 4)\n             (f4 6) (f4 nil) (f5 2 3) (f5 nil 3))",
      al_list(
        int64_t{6},
        int64_t{0},
        int64_t{6},
        nullptr,
        int64_t{10},
        int64_t{-1},
        int64_t{-1},
        int64_t{12},
        nullptr,
        al_list(int64_t{2}, int64_t{5}),
        nullptr
      ),
      xae_make_env()
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_run(
          "t18-if-match-and-when-match-scoping",
          "(let ((x 99))\n         (list\n           (if-match (record (:a x)) (map ':a 7) x (+ x 1))\n           (if-match (record (:a x)) (map ':b 7) x (+ x 1))\n           (if-match (: n i64) \"nope\" n)\n           (when-match (record (:a x) (:b :opt y 5)) (map ':a 3) (+ x y))\n           (when-match (record (:a x)) (map ':b 3) (+ x 1))))",
          al_list(int64_t{7}, int64_t{100}, nullptr, int64_t{8}, nullptr),
          xae_make_env()
        ),
        [&]() -> AlVal {
          return al_and(
            xae_assert_run(
              "t18-modules-and-macros-with-t18",
              "(module m\n         (export run)\n         (def dflt-val () 40)\n         (def run (v)\n           (if-some ((m0 v))\n             (if-match (record (:a a) (:b :opt b (dflt-val))) m0\n               (+ a b)\n               -1)\n             -2)))\n       (import m)\n       (defmacro add1 (e) `(+ ,e 1))\n       (list (m/run (map ':a 2))\n             (m/run nil)\n             (match (map ':a 10)\n               ((record (:a x) (:b :opt y (add1 4))) (+ x y))))",
              al_list(int64_t{42}, int64_t{-2}, int64_t{15}),
              xae_make_env()
            ),
            [&]() -> AlVal {
              return al_and(
                xae_assert_err_msg(
                  "t18-reserved-defmacro-if-some",
                  "(defmacro if-some (a b) b)",
                  "Cannot define defmacro with reserved name: if-some",
                  xae_make_env()
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_assert_err_msg(
                      "t18-reserved-defmacro-when-some",
                      "(defmacro when-some (a b) b)",
                      "Cannot define defmacro with reserved name: when-some",
                      xae_make_env()
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_assert_err_msg(
                          "t18-reserved-defmacro-if-match",
                          "(defmacro if-match (a b) b)",
                          "Cannot define defmacro with reserved name: if-match",
                          xae_make_env()
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_assert_err_msg(
                              "t18-reserved-defmacro-when-match",
                              "(defmacro when-match (a b) b)",
                              "Cannot define defmacro with reserved name: when-match",
                              xae_make_env()
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xae_assert_err_msg(
                                  "t18-thread-bad-if-some",
                                  "(->> 1 (if-some (x 2)))",
                                  "Invalid ->> step:",
                                  xae_make_env()
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_assert_err_msg(
                                      "t18-thread-bad-when-match",
                                      "(->> 1 (when-match _ 2))",
                                      "Invalid ->> step:",
                                      xae_make_env()
                                    ),
                                    [&]() -> AlVal {
                                      return xae_assert_err_msg(
                                        "t18-thread-bad-nil-head",
                                        "(->> 1 (nil 2))",
                                        "Invalid ->> step:",
                                        xae_make_env()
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

/// Suite 20 part 6: exact Section 6 diagnostics for record patterns, type patterns, and reserved variants.
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t18_diagnostics_a() {
  return al_and(
    xae_assert_err_msg(
      "t18-diag-non-kw-key",
      "(def f (v) (match v ((record (foo x)) x)))",
      "Match error: record pattern key must be a keyword symbol, got foo",
      xae_make_env()
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_err_msg(
          "t18-diag-dup-key",
          "(def f (v) (match v ((record (:a x) (:a y)) x)))",
          "Match error: duplicate record pattern key :a",
          xae_make_env()
        ),
        [&]() -> AlVal {
          return al_and(
            xae_assert_err_msg(
              "t18-diag-malformed-fpat",
              "(def f (v) (match v ((record (:a :bad x)) x)))",
              "Match error: malformed record field pattern (:a :bad x), expected (:k), (:k p), (:k :opt p) or (:k :opt binder default)",
              xae_make_env()
            ),
            [&]() -> AlVal {
              return al_and(
                xae_assert_err_msg(
                  "t18-diag-dflt-refutable",
                  "(def f (v) (match v ((record (:a :opt (cons x y) 1)) x)))",
                  "Match error: record pattern default for :a needs a binder or _ (a refutable pattern cannot follow a default)",
                  xae_make_env()
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_assert_err_msg(
                      "t18-diag-pun-t",
                      "(def f (v) (match v ((record (:t)) 1)))",
                      "Match error: record pattern pun (:t) cannot bind t; write (:t name)",
                      xae_make_env()
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_assert_err_msg(
                          "t18-diag-pun-nil",
                          "(def f (v) (match v ((record (:nil)) 1)))",
                          "Match error: record pattern pun (:nil) cannot bind nil; write (:nil name)",
                          xae_make_env()
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_assert_err_msg(
                              "t18-diag-dflt-binder-nil",
                              "(def f (v) (match v ((record (:a :opt nil 5)) 1)))",
                              "Match error: record pattern pun (:a :opt nil 5) cannot bind nil; write (:a name)",
                              xae_make_env()
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xae_assert_err_msg(
                                  "t18-diag-dflt-in-or",
                                  "(def f (v) (match v ((or (record (:a :opt x 1)) (record (:a x))) x)))",
                                  "Match error: record pattern defaults are not allowed inside an or pattern",
                                  xae_make_env()
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_assert_err_msg(
                                      "t18-diag-open-not-last",
                                      "(def f (v) (match v ((record &open (:a x)) x)))",
                                      "Match error: &open must end a record pattern",
                                      xae_make_env()
                                    ),
                                    [&]() -> AlVal {
                                      return al_and(
                                        xae_assert_err_msg(
                                          "t18-diag-dup-pun-var",
                                          "(def f (v) (match v ((record (:a) (:b a)) a)))",
                                          "Match error: duplicate pattern variable a",
                                          xae_make_env()
                                        ),
                                        [&]() -> AlVal {
                                          return al_and(
                                            xae_assert_err_msg(
                                              "t18-diag-pun-nullary-variant",
                                              "(data Sh (Ci (r f64)) (None0)) (def f (r) (match r ((record (:None0)) None0)))",
                                              "Match error: record pattern pun (:none0) names a variant; write (:none0 name)",
                                              xae_make_env()
                                            ),
                                            [&]() -> AlVal {
                                              return al_and(
                                                xae_assert_err_msg(
                                                  "t18-diag-pun-bare-nullary-variant",
                                                  "(data Opt (Some i64) None) (def f (r) (match r ((record (:none)) none)))",
                                                  "Match error: record pattern pun (:none) names a variant; write (:none name)",
                                                  xae_make_env()
                                                ),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    xae_assert_err_msg(
                                                      "t18-diag-dflt-binder-variant",
                                                      "(data Opt (Some i64) None) (def f (r) (match r ((record (:x :opt none 0)) 1)))",
                                                      "Match error: record pattern default for :x needs a binder or _ (a variant is not a binder)",
                                                      xae_make_env()
                                                    ),
                                                    [&]() -> AlVal {
                                                      return xae_assert_run(
                                                        "t18-explicit-binder-for-variant-key-ok",
                                                        "(data Sh (Ci (r f64)) (None0)) (def f (r) (match r ((record (:None0 v)) v))) (f (map ':None0 42))",
                                                        int64_t{42},
                                                        xae_make_env()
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

/// Suite 20 part 7: exact Section 6 diagnostics for type patterns, reserved variants, and binding forms.
// effects: (!io !fs !net !exec !actors !jit !try)
[[nodiscard]] AlVal xae_test_t18_diagnostics_b() {
  return al_and(
    xae_assert_err_msg(
      "t18-diag-bad-ty-pat",
      "(def f (v) (match v ((: x) x)))",
      "Match error: type pattern expects (: pattern type), got (: x)",
      xae_make_env()
    ),
    [&]() -> AlVal {
      return al_and(
        xae_assert_err_msg(
          "t18-diag-unknown-ty",
          "(def f (v) (match v ((: x NoSuchType) x)))",
          "Match error: type pattern cannot test nosuchtype",
          xae_make_env()
        ),
        [&]() -> AlVal {
          return al_and(
            xae_assert_err_msg(
              "t18-diag-tparam-ty",
              "(def (f a) ((v a)) (match v ((: x a) x)))",
              "Match error: type pattern cannot test a",
              xae_make_env()
            ),
            [&]() -> AlVal {
              return al_and(
                xae_assert_err_msg(
                  "t18-diag-reserved-var-record",
                  "(data Bad (record (x i64)))",
                  "Data error: reserved variant name record",
                  xae_make_env()
                ),
                [&]() -> AlVal {
                  return al_and(
                    xae_assert_err_msg(
                      "t18-diag-reserved-var-colon",
                      "(data Bad (: (x i64)))",
                      "Data error: reserved variant name :",
                      xae_make_env()
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xae_assert_err_msg(
                          "t18-diag-if-some-bad-bnds",
                          "(def f (e) (if-some ((x i64) e) x 0))",
                          "if-some: expected (var expr) or ((var expr) ...) with valid variable symbols",
                          xae_make_env()
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            xae_assert_err_msg(
                              "t18-diag-when-some-bad-bnds",
                              "(def f (e) (when-some (nil e) 1))",
                              "when-some: expected (var expr) or ((var expr) ...) with valid variable symbols",
                              xae_make_env()
                            ),
                            [&]() -> AlVal {
                              return al_and(
                                xae_assert_err_msg(
                                  "t18-diag-if-some-too-many-else",
                                  "(def f (e) (if-some (x e) x 1 2))",
                                  "if-some: expected at most 1 else expression",
                                  xae_make_env()
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xae_assert_err_msg(
                                      "t18-diag-if-match-bad-arity",
                                      "(def f (e) (if-match x e))",
                                      "if-match: expected (if-match pattern expr then [else])",
                                      xae_make_env()
                                    ),
                                    [&]() -> AlVal {
                                      return xae_assert_err_msg(
                                        "t18-diag-when-match-bad-arity",
                                        "(def f (e) (when-match x e))",
                                        "when-match: expected (when-match pattern expr body ...)",
                                        xae_make_env()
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

