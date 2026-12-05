/*
 * bench/mobile/compile/pulse_feed_bench.cpp -- Matched C++ STL `pulse_feed`
 * implementation used for docs/EXP-MOBILE.md §7.2 compile & iteration suite.
 * Same semantics as the Alien/C11/ObjC/Java/Go matched implementations.
 *
 * Build:
 *   clang++ -std=c++20 -O2 -Wall -Wextra -Werror \
 *       -o pulse_feed_bench_cpp bench/mobile/compile/pulse_feed_bench.cpp
 */
#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <functional>
#include <string>
#include <unordered_map>
#include <vector>

struct State {
    std::int64_t bumped = 0;
    bool filter_on = true;
    std::string query;
};

static State g_state;

static void bump(State &s)             { ++s.bumped; }
static void toggle(State &s, bool v)   { s.filter_on = v; }
static void set_query(State &s, const std::string &q) {
    s.query.assign(q.begin(), q.begin() + std::min<std::size_t>(q.size(), 63));
}

static std::string row_text(const State &s, std::int64_t idx) {
    return idx == 0 ? ("Likes: " + std::to_string(s.bumped))
                    : ("Pulse " + std::to_string(idx));
}

static std::uint64_t visible_hash(const State &s) {
    std::uint64_t h = 0xcbf29ce484222325ULL;
    auto mix = [&](const std::string &str) {
        for (unsigned char c : str) h = (h ^ c) * 0x100000001b3ULL;
    };
    mix("Pulse Feed (" + std::to_string(s.bumped) + " likes)");
    h = (h ^ (s.filter_on ? 1U : 0U)) * 0x100000001b3ULL;
    mix(s.query);
    for (std::int64_t row = 0; row < 16; ++row) mix(row_text(s, row));
    return h;
}

int main(int argc, char **argv) {
    int frames = argc >= 2 ? std::atoi(argv[1]) : 200;
    std::unordered_map<std::string, std::function<void(State &, int)>> ops;
    ops["bump"]   = [](State &s, int)       { bump(s); };
    ops["toggle"] = [](State &s, int t)     { toggle(s, t & 1); };
    ops["query"]  = [](State &s, int t)     {
        char q[8];
        std::snprintf(q, sizeof(q), "q%03d", t);
        set_query(s, q);
    };
    for (int t = 0; t < frames; ++t) {
        const char *k = (t % 3 == 0) ? "bump" : (t % 5 == 0 ? "toggle" : "query");
        ops[k](g_state, t);
    }
    auto h = visible_hash(g_state);
    std::printf("{\"impl\":\"cxx\",\"frames\":%d,\"bumped\":%lld,"
                "\"filter_on\":%d,\"visible_hash\":\"%016llx\"}\n",
                frames, (long long)g_state.bumped,
                g_state.filter_on ? 1 : 0, (unsigned long long)h);
    return 0;
}
