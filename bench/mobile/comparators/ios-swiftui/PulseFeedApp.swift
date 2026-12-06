// Match examples/mobile/pulse_feed.aln: 10,000 lazy 40 pt rows, no controls.
import Combine
import SwiftUI
import UIKit

private struct FeedOffset: PreferenceKey {
    static let defaultValue: CGFloat? = nil
    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) {
        value = nextValue() ?? value
    }
}

@MainActor
private final class ScrollProbe: ObservableObject {
    var offset: CGFloat?

    private var hasKeyWindow: Bool {
        UIApplication.shared.connectedScenes.contains {
            guard let scene = $0 as? UIWindowScene else { return false }
            return scene.activationState == .foregroundActive && scene.windows.contains {
                $0.isKeyWindow && !$0.isHidden && !$0.bounds.isEmpty
            }
        }
    }

    private func waitForPosition(_ expected: CGFloat) async -> Bool {
        for _ in 0..<100 {
            if Task.isCancelled { return false }
            if hasKeyWindow, let y = offset, abs(y - expected) < 1 { return true }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        return false
    }

    func run(_ proxy: ScrollViewProxy) async {
        guard await waitForPosition(0) else { return }
        var accepted = 0
        for row in [80, 160, 40, 0] {
            proxy.scrollTo(row, anchor: .top)
            guard await waitForPosition(CGFloat(row) * 40) else { return }
            accepted += 1
        }
        // The runner reads this atomic report from this launch's data container.
        // This is a geometry/readiness check, not a SwiftUI frame-time sample.
        let report = "{\"first_window_ready\":true,\"accepted_scroll_turns\":\(accepted)}\n"
        let path = URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent("Documents/sim-smoke.json")
        do {
            try Data(report.utf8).write(to: path, options: .atomic)
        } catch {
            NSLog("SwiftUI smoke report: %@", error.localizedDescription)
        }
    }
}

@MainActor
private struct PulseFeedView: View {
    private let smoke = ProcessInfo.processInfo.arguments.contains("--sim-smoke")
    @StateObject private var probe = ScrollProbe()
    @ScaledMetric(relativeTo: .body) private var labelSize: CGFloat = 14

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(0..<10_000, id: \.self) { idx in
                        Text("Pulse \(idx)").font(.system(size: labelSize))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(height: 40)
                    }
                }
                .background {
                    if smoke {
                        GeometryReader { geometry in
                            Color.clear.preference(key: FeedOffset.self,
                                value: -geometry.frame(in: .named("feed-viewport")).minY)
                        }
                    }
                }
            }
            .coordinateSpace(name: "feed-viewport")
            .onPreferenceChange(FeedOffset.self) { y in
                Task { @MainActor in probe.offset = y }
            }
            .task {
                if smoke { await probe.run(proxy) }
            }
        }
    }
}

@main
struct PulseFeedApp: App {
    var body: some Scene {
        WindowGroup { PulseFeedView() }
    }
}
