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

/// On-device AlienPic 2.2 persistence, BM25 search, and 60-bit HLC LWW multi-device
/// register merge store for touch.bridge.db.v1 (protocol-identical to web/db.mjs).
@MainActor
final class AlienPicLocalDbStore: ObservableObject {
    private static let storageKey = "alienpic:db:v2"
    private static let worlds = ["Europa", "Mars", "Kepler", "Pandora", "Titan", "Gliese"]
    private static let creators = [
        "Zorp", "Xen", "Nova", "Lux", "Krix", "Vix",
        "Luma", "Kira", "Dex", "Syla", "Talo", "Mira",
    ]
    private static let seedCount = 24

    struct CommentRecord: Codable {
        var pid: Int
        var body: String
    }

    struct LwwVersion: Codable {
        var hlc: Int64
        var peer: String
    }

    struct Snapshot: Codable {
        var tx: Int = 0
        var syncMerges: Int = 0
        var hlcClock: Int64 = 1000
        var likes: [Int] = []
        var unlikes: [Int] = []
        var saved: [Int] = []
        var follows: [Int] = []
        var comments: [CommentRecord] = []
        var regVersions: [String: LwwVersion] = [:]
    }

    @Published private(set) var snapshot: Snapshot
    weak var activeBox: AMSwiftUIConfigBox?

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode(Snapshot.self, from: data) {
            self.snapshot = decoded
        } else {
            self.snapshot = Snapshot()
        }
    }

    private func persist() {
        if let encoded = try? JSONEncoder().encode(snapshot) {
            UserDefaults.standard.set(encoded, forKey: Self.storageKey)
        }
    }

    private func emit(_ op: Int32, _ a1: Int, _ a2: Int, _ txt: String = "") {
        guard let box = activeBox else { return }
        let u1 = a1 >= 0 ? UInt32(a1) : UInt32(bitPattern: Int32(a1))
        box.emitEvent(op, u1, Int32(a2), txt)
    }

    func attachAndHydrate(box: AMSwiftUIConfigBox) {
        activeBox = box
        DispatchQueue.main.async { [weak self] in
            self?.hydrate()
        }
    }

    func hydrate() {
        for pid in snapshot.likes { emit(1, pid, 0) }
        for pid in snapshot.unlikes { emit(6, pid, 0) }
        for pid in snapshot.saved { emit(2, pid, 0) }
        for uid in snapshot.follows { emit(3, uid, 0) }
        for cm in snapshot.comments { emit(4, cm.pid, 0, cm.body) }
        if snapshot.syncMerges > 0 { emit(8, snapshot.syncMerges, 0) }
        emit(5, snapshot.tx, Self.seedCount)
    }

    private static func tokenize(_ text: String) -> [String] {
        var out: [String] = []
        var cur = ""
        for scalar in text.lowercased().unicodeScalars {
            let v = scalar.value
            if (v >= 97 && v <= 122) || (v >= 48 && v <= 57) {
                cur.unicodeScalars.append(scalar)
            } else if !cur.isEmpty {
                out.append(cur)
                cur = ""
            }
        }
        if !cur.isEmpty { out.append(cur) }
        return out
    }

    private func docTitle(pid: Int) -> String {
        let w = Self.worlds[pid % Self.worlds.count]
        let c = Self.creators[pid % Self.creators.count]
        return "\(w) #\(pid) by @\(c.lowercased())"
    }

    private func searchBm25(_ query: String) -> (count: Int, topId: Int, topTitle: String) {
        let qTerms = Array(Set(Self.tokenize(query)))
        if qTerms.isEmpty { return (0, -1, "") }

        var docs: [(id: Int, title: String, tokens: [String])] = []
        var totalLen = 0
        for i in 0..<Self.seedCount {
            let w = Self.worlds[i % Self.worlds.count]
            let c = Self.creators[i % Self.creators.count]
            let extra = snapshot.comments.filter { $0.pid == i }.map { $0.body }.joined(separator: " ")
            let title = docTitle(pid: i)
            let toks = Self.tokenize("\(w) \(c) photo \(i) alien cosmos \(extra)")
            totalLen += toks.count
            docs.append((i, title, toks))
        }
        let avgdl = max(1.0, Double(totalLen) / Double(docs.count))
        var df: [String: Int] = [:]
        for t in qTerms {
            var c = 0
            for d in docs where d.tokens.contains(where: { $0 == t || $0.hasPrefix(t) }) { c += 1 }
            df[t] = c
        }

        var scored: [(id: Int, title: String, score: Double)] = []
        let k1 = 1.2
        let b = 0.75
        let nDocs = Double(docs.count)
        for d in docs {
            var score = 0.0
            let dl = Double(d.tokens.count)
            for t in qTerms {
                let tf = Double(d.tokens.filter { $0 == t || $0.hasPrefix(t) }.count)
                if tf > 0.0 {
                    let dfi = Double(df[t] ?? 0)
                    let idf = log((nDocs - dfi + 0.5) / (dfi + 0.5) + 1.0)
                    score += idf * ((tf * (k1 + 1.0)) / (tf + k1 * (1.0 - b + b * dl / avgdl)))
                }
            }
            if score > 0.0 { scored.append((d.id, d.title, score)) }
        }
        scored.sort { a, b in
            if abs(a.score - b.score) > 1e-9 { return a.score > b.score }
            return a.id < b.id
        }
        guard let top = scored.first else { return (0, -1, "") }
        return (scored.count, top.id, top.title)
    }

    private func toggleInt(_ arr: inout [Int], _ v: Int) {
        if let idx = arr.firstIndex(of: v) {
            arr.remove(at: idx)
        } else {
            arr.append(v)
        }
    }

    /// Parse flat JSON body {"store":"...","mode":"...","query":"..."} and execute synchronously.
    func applyFlatJson(_ body: String) -> (status: Int32, detail: String) {
        guard let data = body.data(using: .utf8),
              let raw = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: String],
              let store = raw["store"], !store.isEmpty,
              let mode = raw["mode"], !mode.isEmpty,
              let query = raw["query"], !query.isEmpty
        else {
            return (-26, "")
        }

        if query.hasPrefix("search:") {
            let term = String(query.dropFirst("search:".count))
            let res = searchBm25(term)
            DispatchQueue.main.async { [weak self] in
                self?.emit(7, res.count, res.topId, res.topTitle)
            }
            return (0, "bm25:\(res.count)")
        }

        snapshot.hlcClock += 1
        snapshot.tx += 1

        if query.hasPrefix("like:"), let pid = Int(query.dropFirst("like:".count)) {
            snapshot.unlikes.removeAll { $0 == pid }
            if !snapshot.likes.contains(pid) { snapshot.likes.append(pid) }
            snapshot.regVersions["like:\(pid)"] = LwwVersion(hlc: snapshot.hlcClock, peer: "ios-local")
        } else if query.hasPrefix("unlike:"), let pid = Int(query.dropFirst("unlike:".count)) {
            snapshot.likes.removeAll { $0 == pid }
            if !snapshot.unlikes.contains(pid) { snapshot.unlikes.append(pid) }
            snapshot.regVersions["like:\(pid)"] = LwwVersion(hlc: snapshot.hlcClock, peer: "ios-local")
        } else if query.hasPrefix("bookmark:"), let pid = Int(query.dropFirst("bookmark:".count)) {
            toggleInt(&snapshot.saved, pid)
        } else if query.hasPrefix("follow:"), let uid = Int(query.dropFirst("follow:".count)) {
            toggleInt(&snapshot.follows, uid)
        } else if query.hasPrefix("comment:") {
            let rest = String(query.dropFirst("comment:".count))
            if let colon = rest.firstIndex(of: ":"),
               let pid = Int(rest[..<colon]) {
                let text = String(rest[rest.index(after: colon)...])
                if !text.isEmpty {
                    snapshot.comments.append(CommentRecord(pid: pid, body: text))
                }
            }
        } else if query.hasPrefix("sync_remote:") {
            let parts = query.split(separator: ":", maxSplits: 5).map(String.init)
            if parts.count >= 4, let pid = Int(parts[2]) {
                let kind = parts[1]
                let val = parts[3]
                let remoteHlc = parts.count >= 5 ? (Int64(parts[4]) ?? (snapshot.hlcClock + 10)) : (snapshot.hlcClock + 10)
                let peer = parts.count >= 6 ? parts[5] : "peer"
                let key = "\(kind):\(pid)"
                let prev = snapshot.regVersions[key]
                let wins = (prev == nil) || (remoteHlc > prev!.hlc) || (remoteHlc == prev!.hlc && peer >= prev!.peer)
                if wins {
                    snapshot.hlcClock = max(snapshot.hlcClock, remoteHlc) + 1
                    snapshot.regVersions[key] = LwwVersion(hlc: remoteHlc, peer: peer)
                    if kind == "like" {
                        if val == "1" {
                            snapshot.unlikes.removeAll { $0 == pid }
                            if !snapshot.likes.contains(pid) { snapshot.likes.append(pid) }
                        } else {
                            snapshot.likes.removeAll { $0 == pid }
                            if !snapshot.unlikes.contains(pid) { snapshot.unlikes.append(pid) }
                        }
                    }
                    snapshot.syncMerges += 1
                    let merges = snapshot.syncMerges
                    DispatchQueue.main.async { [weak self] in
                        if kind == "like" {
                            self?.emit(val == "1" ? 1 : 6, pid, 0)
                        }
                        self?.emit(8, merges, pid)
                    }
                }
            }
        }

        persist()
        return (0, "db:tx=\(snapshot.tx)")
    }
}

/// Compact status strip & hydration emitter for AlienPic's touch.bridge.db.v1 bridge.
struct AlienPicDbBridgeView: View {
    @ObservedObject var box: AMSwiftUIConfigBox
    @ObservedObject var store: AlienPicLocalDbStore

    var body: some View {
        let cfgTx = (try? JSONSerialization.jsonObject(with: Data(box.config.utf8)) as? [String: String])?["tx"]
        let tx = max(store.snapshot.tx, Int(cfgTx ?? "0") ?? 0)
        let hlcText = store.snapshot.syncMerges > 0 ? " · HLC \(store.snapshot.syncMerges)" : ""
        HStack {
            Text("AlienDB Mobile · 24 · tx #\(tx)\(hlcText) · touch.bridge.db.v1")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.teal)
            Spacer()
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .onAppear {
            store.attachAndHydrate(box: box)
        }
    }
}

/// Registers AlienPic's SwiftUI native views and standard/DB native effects on an AMUIKitViewController.
@objc(AlienPicNativeBridge)
public final class AlienPicNativeBridge: NSObject {
    @MainActor @objc public static func register(on hostController: AMUIKitViewController) {
        hostController.registerStandardNativeEffects()
        let dbStore = MainActor.assumeIsolated { AlienPicLocalDbStore() }
        AMSwiftUIBridge.register(on: hostController, kind: "alienpic.world_card") { box in
            AlienPicWorldCardView(box: box)
        }
        AMSwiftUIBridge.register(on: hostController, kind: "alienpic.db_bridge") { box in
            AlienPicDbBridgeView(box: box, store: dbStore)
        }
        hostController.registerNativeEffectService("touch.bridge.db.v1") { _, _, body, complete in
            let rawBody = body ?? ""
            let work = {
                let res = MainActor.assumeIsolated { dbStore.applyFlatJson(rawBody) }
                complete?(res.status, res.detail)
            }
            if Thread.isMainThread {
                work()
            } else {
                DispatchQueue.main.async(execute: work)
            }
        }
    }
}
