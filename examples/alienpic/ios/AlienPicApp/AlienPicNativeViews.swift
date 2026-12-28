import SwiftUI
import UIKit

/// AlienPic's native SwiftUI world card.
struct AlienPicWorldCardView: View {
    @ObservedObject var box: AMSwiftUIConfigBox

    private var m: [String: String] {
        let d = ["world": "Europa", "author": "@zorp", "gravity": "--", "atmosphere": "--", "likes": "0",
                 "bookmarked": "0", "post_id": "0"]
        guard let raw = try? JSONSerialization.jsonObject(with: Data(box.config.utf8)) as? [String: String]
        else { return d.merging(["gravity": "0.13g", "atmosphere": "O2", "likes": "420"]) { _, n in n } }
        return d.merging(raw) { _, n in n }
    }

    var body: some View {
        let m = m, saved = m["bookmarked"] == "1", shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "sparkles").font(.system(size: 18, weight: .semibold)).foregroundStyle(.teal)
                VStack(alignment: .leading, spacing: 2) {
                    Text(m["world"]!).font(.headline)
                    Text("\(m["author"]!) \u{b7} SwiftUI Native Bridge").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    box.emitEvent(1, UInt32(m["post_id"] ?? "0") ?? 0, 0, "{\"bookmarked\":\"\(saved ? 0 : 1)\"}")
                } label: {
                    Label(saved ? "Saved" : "Save", systemImage: saved ? "bookmark.fill" : "bookmark")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(saved ? .teal : .indigo)
            }
            HStack(spacing: 12) {
                ForEach([("globe.americas.fill", "Gravity", "gravity"), ("wind", "Atmo", "atmosphere"),
                         ("heart.fill", "Likes", "likes")], id: \.0) { pill($0.0, $0.1, m[$0.2]!) }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(.ultraThinMaterial, in: shape)
        .overlay(shape.strokeBorder(Color.teal.opacity(0.35)))
    }

    private func pill(_ icon: String, _ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.caption2).foregroundStyle(.teal)
                Text(label).font(.caption2).foregroundStyle(.secondary)
            }
            Text(value).font(.caption.weight(.semibold)).foregroundStyle(.primary)
        }
        .padding(.horizontal, 8).padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
    }
}

/// AlienPic persistence, search and register merges.
@MainActor
final class AlienPicLocalDbStore: ObservableObject {
    private static let storageKey = "alienpic:db:v2"
    private static let worlds = ["Europa", "Mars", "Kepler", "Pandora", "Titan", "Gliese"]
    private static let creators = ["Zorp", "Xen", "Nova", "Lux", "Krix", "Vix", "Luma", "Kira", "Dex", "Syla", "Talo", "Mira"]
    private static let seeds = 24
    /// A clock at or above this already has its 16-bit counter, whoever wrote the store.
    private static let clockWithCounter: Int64 = 1 << 47
    /// The register carrying format 1 through a downgrade. Writes can't name it: their keys have a colon.
    private static let formatKey = "format1"

    struct CommentRecord: Codable { var pid: Int, body: String }
    struct LwwVersion: Codable { var hlc: Int64, peer: String }
    struct Snapshot: Codable {
        var version: Int? = nil, tx = 0, syncMerges = 0
        var hlcClock: Int64 = 0 // milliseconds above a 16-bit counter
        var likes: [Int] = [], unlikes: [Int] = [], saved: [Int] = [], follows: [Int] = []
        var comments: [CommentRecord] = [], regVersions: [String: LwwVersion] = [:]
    }

    @Published private(set) var snapshot: Snapshot
    weak var activeBox: AMSwiftUIConfigBox?
    /// How many writes each like, save and follow has had, so a late answer can't undo a newer tap.
    private var writeSeq: [String: Int] = [:]
    /// Store the snapshot, and return whether it is there.
    var save: (Data) -> Bool = {
        UserDefaults.standard.set($0, forKey: AlienPicLocalDbStore.storageKey)
        return UserDefaults.standard.data(forKey: AlienPicLocalDbStore.storageKey) == $0
    }

    init() {
        let data = UserDefaults.standard.data(forKey: Self.storageKey)
        self.snapshot = data.flatMap { try? JSONDecoder().decode(Snapshot.self, from: $0) } ?? Snapshot()
        // The version, not a clock's size, says whether it was converted. An older app drops that field
        // but keeps registers, so formatKey survives it; size alone can't tell converted from unconverted.
        if (snapshot.version ?? 0) < 1 && snapshot.regVersions[Self.formatKey] == nil {
            if snapshot.hlcClock < Self.clockWithCounter { snapshot.hlcClock <<= 16 }
            for (key, v) in snapshot.regVersions where v.hlc < Self.clockWithCounter {
                snapshot.regVersions[key]!.hlc = v.hlc << 16
            }
        }
        if (snapshot.version ?? 0) < 1 { snapshot.version = 1 }
        snapshot.regVersions[Self.formatKey] = LwwVersion(hlc: 0, peer: "1")
    }

    private func persist() -> Bool { (try? JSONEncoder().encode(snapshot)).map(save) ?? false }

    private func emit(_ op: Int, _ a1: Int, _ a2: Int, _ txt: String = "") {
        activeBox?.emitEvent(Int32(op), UInt32(clamping: a1), Int32(clamping: a2), txt)
    }

    func attachAndHydrate(box: AMSwiftUIConfigBox) {
        activeBox = box
        DispatchQueue.main.async { [weak self] in self?.hydrate() }
    }

    /// Send what is stored, merges first so their toast can't replace a refusal's.
    func hydrate(refused: String? = nil, photo: Int = 0) {
        if snapshot.syncMerges > 0 { emit(8, snapshot.syncMerges, 0) }
        if let refused { emit(9, photo, 0, refused) }
        // A comment refusal sends no lists or comments.
        if photo == 0 { for (op, ids) in [(1, snapshot.likes), (6, snapshot.unlikes), (2, snapshot.saved), (3, snapshot.follows)] {
            for id in ids { emit(op, id, 0) }
        } }
        if refused == nil { for cm in snapshot.comments { emit(4, cm.pid, 0, cm.body) } }
        emit(5, snapshot.tx, Self.seeds)
    }

    private static func tokenize(_ text: String) -> [String] {
        text.lowercased().unicodeScalars.split { !(97...122 ~= $0.value || 48...57 ~= $0.value) }.map(String.init)
    }

    private func searchBm25(_ query: String) -> (count: Int, topId: Int, topTitle: String) {
        let terms = Set(Self.tokenize(query)), n = Double(Self.seeds)
        let names = (0..<Self.seeds).map { (Self.worlds[$0 % 6], Self.creators[$0 % 12]) }
        let docs = names.enumerated().map { i, name in
            let extra = snapshot.comments.filter { $0.pid == i }.map(\.body).joined(separator: " ")
            return Self.tokenize("\(name.0) \(name.1) photo \(i) alien cosmos \(extra)")
        }
        let avgdl = Double(docs.map(\.count).reduce(0, +)) / n
        var scores = [Double](repeating: 0, count: docs.count)
        for t in terms {
            let tfs = docs.map { d in Double(d.filter { $0.hasPrefix(t) }.count) }
            let df = Double(tfs.filter { $0 > 0 }.count), idf = log((n - df + 0.5) / (df + 0.5) + 1.0)
            for (i, tf) in tfs.enumerated() {
                scores[i] += idf * (tf * 2.2) / (tf + 1.2 * (0.25 + 0.75 * Double(docs[i].count) / avgdl))
            }
        }
        let hits = scores.filter { $0 > 0 } // the top is the first as good as the best
        guard let best = hits.max(), let top = scores.firstIndex(where: { $0 >= best - 1e-9 }) else { return (0, -1, "") }
        return (hits.count, top, "\(names[top].0) #\(top) by @\(names[top].1.lowercased())")
    }

    private static func put(_ xs: inout [Int], _ id: Int, _ on: Bool) {
        xs = xs.filter { $0 != id } + (on ? [id] : [])
    }

    /// The value of a string of digits up to max.
    private static func num(_ s: String, _ max: Int64) -> Int64? {
        guard s.utf8.allSatisfy({ $0 >= 48 && $0 <= 57 }), let v = Int64(s), v <= max else { return nil }
        return v
    }

    /// Apply a write with the reference limits. A losing remote write sends its merge alone.
    private func applyMutation(_ query: String) -> Bool {
        let before = snapshot
        let remote = query.hasPrefix("sync_remote:"), comment = query.hasPrefix("comment:")
        // By scalar: a text that starts with a combining mark would hide the colon before it.
        let p = query.unicodeScalars.dropFirst(remote ? 12 : 0)
            .split(separator: ":", maxSplits: comment ? 2 : .max, omittingEmptySubsequences: false).map(String.init)
        guard p.count == (remote ? 5 : 3), let n = Self.num(p[1], p[0] == "follow" ? 11 : 9999) else { return false }
        let id = Int(n)
        var answer: (@MainActor @Sendable () -> Void)?
        if comment {
            if p[2].isEmpty || p[2].utf8.count > 280 { return false }
            snapshot.comments.append(CommentRecord(pid: id, body: p[2]))
        } else {
            let lists: [String: WritableKeyPath<Snapshot, [Int]>] = ["like": \.likes, "save": \.saved, "follow": \.follows]
            // The reference's next-write time. A device over a day ahead is refused.
            let now = 1_700_000_001_000 + Int64(snapshot.tx) * 1000
            guard let list = lists[p[0]], p[2] == "0" || p[2] == "1",
                  let ms = remote ? Self.num(p[3], now + 86_400_000) : now,
                  let device = remote ? Self.num(p[4], 65535) : 1, ms > 0, !remote || device > 1 else { return false }
            let on = p[2] == "1", key = "\(p[0]):\(id)"
            snapshot.hlcClock = max((remote ? max(snapshot.hlcClock, ms << 16) : snapshot.hlcClock) + 1, now << 16)
            let hlc = remote ? ms << 16 : snapshot.hlcClock
            let prev = snapshot.regVersions[key], had = snapshot[keyPath: list].contains(id)
            // The newer clock wins, then the higher device, then "off", as in lib/db_mobile/registers.aln.
            let won = !remote || prev == nil
                || (hlc, device, on ? 0 : 1) >= (prev!.hlc, Int64(prev!.peer) ?? 1, had ? 0 : 1)
            if won {
                Self.put(&snapshot[keyPath: list], id, on)
                if list == \.likes { Self.put(&snapshot.unlikes, id, !on) }
                snapshot.regVersions[key] = LwwVersion(hlc: hlc, peer: "\(device)")
            }
            if remote { snapshot.syncMerges += 1 }
            if won { writeSeq[key, default: 0] += 1 }
            let merges = snapshot.syncMerges, seq = writeSeq[key] ?? 0
            let op = p[0] == "save" ? 2 : p[0] == "follow" ? 3 : on ? 1 : 6
            answer = { [weak self] in
                // A newer write of this field is in flight, and its own answer draws it.
                if won && self?.writeSeq[key] == seq { self?.emit(op, id, op == 2 || op == 3 ? (on ? 0 : 1) : 0) }
                if remote { self?.emit(8, merges, id) }
            }
        }
        snapshot.tx += 1
        guard persist() else { snapshot = before; return false }
        if let answer { DispatchQueue.main.async(execute: answer) }
        return true
    }

    /// One past a refused comment photo, 10001 if it named none, or 0 for another write.
    private static func refusedPhoto(_ query: String) -> Int {
        let p = query.split(separator: ":", omittingEmptySubsequences: false)
        guard p.count >= 3, p[0] == "comment", !p[1].isEmpty,
              p[1].utf8.allSatisfy({ 48...57 ~= $0 }) else { return 0 }
        return num(String(p[1]), 9999).map { Int($0) + 1 } ?? 10001
    }

    /// A flat JSON object of three strings, or nil for anything else.
    private static func flatJson(_ json: String) -> [String: String]? {
        // JSONSerialization keeps one of two equal names silently, but three members have 12 quotes.
        var quotes = 0, escaped = false
        for c in json.utf8 {
            if c == 34 && !escaped { quotes += 1 }
            escaped = c == 92 && !escaped
        }
        return quotes == 12 ? try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: String] : nil
    }

    /// Run one request: JSON first, then unparsed user text belonging to the query.
    func applyFlatJson(_ body: String) -> (status: Int32, detail: String) {
        let parts = body.unicodeScalars.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        let text = parts.count > 1 ? parts[1] : ""
        var query = "", photo = 0
        if let raw = Self.flatJson(parts[0]), raw["store"] == "alienpic_main", raw["mode"] == "aql",
           let q = raw["query"] {
            photo = Self.refusedPhoto(q)
            if !q.isEmpty, !(q + text).utf8.contains(0) { query = q + text }
        }

        if query.utf8.starts(with: "search:".utf8) {
            let res = searchBm25(String(query.unicodeScalars.dropFirst(7)))
            DispatchQueue.main.async { [weak self] in self?.emit(7, res.count, res.topId, res.topTitle) }
            return (0, "bm25:\(res.count)")
        }

        guard query == "sync" || applyMutation(query) else {
            // Start over from what is stored. A failed write queued no state of its own.
            DispatchQueue.main.async { [weak self] in self?.hydrate(refused: text, photo: photo) }
            return (-26, "db:")
        }
        return (0, "db:tx=\(snapshot.tx)")
    }
}

/// AlienPic's database status strip.
struct AlienPicDbBridgeView: View {
    @ObservedObject var box: AMSwiftUIConfigBox
    @ObservedObject var store: AlienPicLocalDbStore

    var body: some View {
        let cfg = try? JSONSerialization.jsonObject(with: Data(box.config.utf8)) as? [String: String]
        let tx = max(store.snapshot.tx, Int(cfg?["tx"] ?? "0") ?? 0)
        let hlcText = store.snapshot.syncMerges > 0 ? " \u{b7} HLC \(store.snapshot.syncMerges)" : ""
        Text("AlienDB Mobile \u{b7} 24 \u{b7} tx #\(tx)\(hlcText) \u{b7} touch.bridge.db.v1")
            .font(.caption2.weight(.semibold)).foregroundStyle(.teal)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .onAppear { store.attachAndHydrate(box: box) }
    }
}

/// Register AlienPic's native views and database effect.
@objc(AlienPicNativeBridge)
public final class AlienPicNativeBridge: NSObject {
    @MainActor @objc public static func register(on hostController: AMUIKitViewController) {
        hostController.registerStandardNativeEffects()
        let dbStore = MainActor.assumeIsolated { AlienPicLocalDbStore() }
        AMSwiftUIBridge.register(on: hostController, kind: "alienpic.world_card") { AlienPicWorldCardView(box: $0) }
        AMSwiftUIBridge.register(on: hostController, kind: "alienpic.db_bridge") { AlienPicDbBridgeView(box: $0, store: dbStore) }
        hostController.registerNativeEffectService("touch.bridge.db.v1") { _, _, body, complete in
            let rawBody = body ?? ""
            let work = {
                let res = MainActor.assumeIsolated { dbStore.applyFlatJson(rawBody) }
                complete?(res.status, res.detail)
            }
            if Thread.isMainThread { work() } else { DispatchQueue.main.async(execute: work) }
        }
    }
}
