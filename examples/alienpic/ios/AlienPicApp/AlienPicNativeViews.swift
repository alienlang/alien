import SwiftUI
import UIKit

/// Live SwiftUI glassmorphic world-telemetry card embedded inside AlienPic's detail sheet
/// via AM_VIEW_NATIVE ("alienpic.world_card") and AMSwiftUIBridge.
struct AlienPicWorldCardView: View {
    @ObservedObject var box: AMSwiftUIConfigBox

    private struct CardModel {
        var world: String = "Europa"
        var author: String = "@zorp"
        var gravity: String = "0.13g"
        var atmosphere: String = "O2"
        var likes: String = "420"
        var bookmarked: Bool = false
        var postId: UInt32 = 0
    }

    private var model: CardModel {
        guard let data = box.config.data(using: .utf8),
              let raw = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: String]
        else {
            return CardModel()
        }
        return CardModel(
            world: raw["world"] ?? "Europa",
            author: raw["author"] ?? "@zorp",
            gravity: raw["gravity"] ?? "--",
            atmosphere: raw["atmosphere"] ?? "--",
            likes: raw["likes"] ?? "0",
            bookmarked: raw["bookmarked"] == "1",
            postId: UInt32(raw["post_id"] ?? "0") ?? 0
        )
    }

    var body: some View {
        let m = model
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.teal)
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.world)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text("\(m.author) · SwiftUI Native Bridge")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    let next = m.bookmarked ? "0" : "1"
                    box.emitEvent(1, m.postId, 0, "{\"bookmarked\":\"\(next)\"}")
                } label: {
                    Label(m.bookmarked ? "Saved" : "Save",
                          systemImage: m.bookmarked ? "bookmark.fill" : "bookmark")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(m.bookmarked ? .teal : .indigo)
            }
            HStack(spacing: 12) {
                telemetryPill(icon: "globe.americas.fill", label: "Gravity", value: m.gravity)
                telemetryPill(icon: "wind", label: "Atmo", value: m.atmosphere)
                telemetryPill(icon: "heart.fill", label: "Likes", value: m.likes)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.teal.opacity(0.35), lineWidth: 1)
        )
    }

    private func telemetryPill(icon: String, label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.caption2).foregroundStyle(.teal)
                Text(label).font(.caption2).foregroundStyle(.secondary)
            }
            Text(value).font(.caption.weight(.semibold)).foregroundStyle(.primary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
    }
}

/// Compact status strip & hydration emitter for AlienPic's touch.bridge.db.v1 bridge.
struct AlienPicDbBridgeView: View {
    @ObservedObject var box: AMSwiftUIConfigBox
    var body: some View {
        let tx = (try? JSONSerialization.jsonObject(with: Data(box.config.utf8)) as? [String: String])?["tx"] ?? "0"
        HStack {
            Text("AlienDB · tx #\(tx) · touch.bridge.db.v1")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.teal)
            Spacer()
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

/// Registers AlienPic's SwiftUI native views and standard/DB native effects on an AMUIKitViewController.
@objc(AlienPicNativeBridge)
public final class AlienPicNativeBridge: NSObject {
    @objc public static func register(on hostController: AMUIKitViewController) {
        hostController.registerStandardNativeEffects()
        AMSwiftUIBridge.register(on: hostController, kind: "alienpic.world_card") { box in
            AlienPicWorldCardView(box: box)
        }
        AMSwiftUIBridge.register(on: hostController, kind: "alienpic.db_bridge") { box in
            AlienPicDbBridgeView(box: box)
        }
    }
}
