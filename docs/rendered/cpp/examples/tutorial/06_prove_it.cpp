// [Alien pure view (cpp) | 4 fns, 0 structs | 0 effectful]

#include <cstddef>
#include <cstdint>
#include <functional>
#include <memory>
#include <optional>
#include <stdexcept>
#include <string>
#include <tuple>
#include <unordered_map>
#include <utility>
#include <variant>
#include <vector>

// Alien C++20 lightweight runtime declarations
static_assert(sizeof(std::size_t) >= 8, "Alien C++20 render prelude requires a 64-bit target");
inline void al_assert(bool ok, const char* kind) { if (!ok) throw std::runtime_error(kind); }

/// Clamps an expense spend into [0, cap] with a machine-checked postcondition.
[[nodiscard]] int64_t clamp_spend(int64_t spend, int64_t cap) {
  al_assert((cap >= int64_t{0}), "requires");
  const int64_t result = [&]() -> int64_t {
    if (spend < int64_t{0}) {
      return int64_t{0};
    } else if (spend > cap) {
      return cap;
    } else {
      return spend;
    }
  }();
  al_assert(((result >= int64_t{0}) && (result <= cap)), "ensures");
  return result;
}

/// Computes remaining non-negative budget after a clamped spend (proven never to underflow below 0).
[[nodiscard]] int64_t safe_remaining(int64_t budget, int64_t spend) {
  al_assert((budget >= int64_t{0}), "requires");
  const int64_t result = (budget - clamp_spend(spend, budget));
  al_assert(((result >= int64_t{0}) && (result <= budget)), "ensures");
  return result;
}

/// Verified terminating recursive sum of 1..n (proven non-negative and overflow-free in 61-bit i64).
[[nodiscard]] int64_t sum_tiers(int64_t n) {
  // decreases: n
  al_assert(((n >= int64_t{0}) && (n <= int64_t{1000})), "requires");
  const int64_t result = [&]() -> int64_t {
    if (n <= int64_t{0}) {
      return int64_t{0};
    } else {
      return (n + sum_tiers((n - int64_t{1})));
    }
  }();
  al_assert(((result >= int64_t{0}) && (result <= (n * int64_t{1000}))), "ensures");
  return result;
}

/// Pure verified entry point combining all three proven invariants.
[[nodiscard]] std::tuple<int64_t, int64_t, int64_t> demo() {
  return std::make_tuple(
    clamp_spend(int64_t{4200}, int64_t{2500}),
    safe_remaining(int64_t{10000}, int64_t{14000}),
    sum_tiers(int64_t{10})
  );
}

