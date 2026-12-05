// bench/mobile/comparators/ios-swiftui/PulseFeedApp.swift
//
// Standalone SwiftUI `pulse_feed` comparator for the docs/EXP-MOBILE.md §9
// matched device benchmark (iPhone 120 Hz). Semantically identical to the
// matched Alien/C11/C++/ObjC/Java/Go/RN implementations: 10,000 virtualized
// rows inside a LazyVStack, header + filter Toggle + search TextField, and
// row 0 bumping a Likes counter on tap.
//
// This file is a source-only scaffold. It is NOT compiled or linked by the
// Linux prototype benchmark runner; see bench_build.sh for the macOS/Xcode
// build + run path that produces real on-device cold / incremental / edit-
// to-first-frame numbers.

import SwiftUI

struct PulseFeedState {
    var bumped: Int64 = 0
    var filterOn: Bool = true
    var query: String = ""
}

struct PulseRow: View {
    let idx: Int
    let bumped: Int64

    var body: some View {
        HStack {
            if idx == 0 {
                Text("Likes: \(bumped)").font(.system(size: 14, weight: .semibold))
            } else {
                Text("Pulse \(idx)").font(.system(size: 14))
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .frame(height: 40)
    }
}

struct PulseFeedView: View {
    @State private var state = PulseFeedState()
    #if BENCH_SCROLL
    @State private var frames: Int = 0
    #endif

    var body: some View {
        VStack(spacing: 0) {
            Text("Pulse Feed (\(state.bumped) likes)")
                .font(.headline)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)

            Toggle("Filter", isOn: $state.filterOn)
                .padding(.horizontal, 12)

            TextField("Search", text: $state.query)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, 12)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(0..<10_000, id: \.self) { idx in
                        PulseRow(idx: idx, bumped: state.bumped)
                            .onTapGesture {
                                if idx == 0 { state.bumped += 1 }
                            }
                    }
                }
            }
        }
        #if BENCH_SCROLL
        .onAppear { runBenchHarness() }
        #endif
    }

    #if BENCH_SCROLL
    // --bench-scroll harness: scroll 500 frames at 60 fps and report p50/p95.
    private func runBenchHarness() {
        // Hook into CADisplayLink in the real build; here we just stub the
        // cadence so the scaffold compiles without a UIKit dependency in the
        // design-time preview path.
    }
    #endif
}

@main
struct PulseFeedApp: App {
    var body: some Scene {
        WindowGroup { PulseFeedView() }
    }
}
