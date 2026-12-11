// ext/touch/ios/swiftui/AMSwiftUIBridge.swift
// Opt-in SwiftUI UIHostingController escape hatch for AM_VIEW_NATIVE
// (ALIEN-UI-DESIGN §5.1). Lean UIKit builds need not link SwiftUI.

#if canImport(SwiftUI) && canImport(UIKit)
import SwiftUI
import UIKit

/// Lock-protected cross-thread update sequence & destruction state (Swift 6 strict-concurrency clean).
private final class AMSwiftUISeqBox: @unchecked Sendable {
    private let lock = NSLock()
    private var latestSeq: UInt64 = 0
    private var destroyed: Bool = false

    func nextIfAlive() -> UInt64? {
        lock.lock()
        defer { lock.unlock() }
        if destroyed { return nil }
        latestSeq &+= 1
        return latestSeq
    }

    func isCurrentAndAlive(_ seq: UInt64) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return !destroyed && seq == latestSeq
    }

    func isAlive() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return !destroyed
    }

    func markDestroyed() {
        lock.lock()
        destroyed = true
        latestSeq &+= 1
        lock.unlock()
    }
}

/// Weak Sendable box for hopping a @MainActor container across DispatchQueue.main.async in update:.
private final class AMSwiftUIWeakContainerBox: @unchecked Sendable {
    weak var container: AMSwiftUIHostContainerView?
    init(_ container: AMSwiftUIHostContainerView) { self.container = container }
}

/// Strong Sendable box for off-main destroy: keeps container alive until main-thread VC teardown & disarm complete.
private final class AMSwiftUIStrongContainerBox: @unchecked Sendable {
    let container: AMSwiftUIHostContainerView
    init(_ container: AMSwiftUIHostContainerView) { self.container = container }
}

/// Main-thread observable config container shared with the hosted SwiftUI View.
@MainActor
public final class AMSwiftUIConfigBox: ObservableObject {
    @Published public var config: String
    private var emitHandler: ((Int32, UInt32, Int32, String) -> Void)?
    private let seqBox: AMSwiftUISeqBox?
    public private(set) var emitEvent: (Int32, UInt32, Int32, String) -> Void = { _, _, _, _ in }

    public convenience init(config: String, emitEvent: @escaping (Int32, UInt32, Int32, String) -> Void) {
        self.init(config: config, seqBox: nil, emitEvent: emitEvent)
    }

    fileprivate init(config: String, seqBox: AMSwiftUISeqBox?, emitEvent: @escaping (Int32, UInt32, Int32, String) -> Void) {
        self.config = config
        self.seqBox = seqBox
        self.emitHandler = emitEvent
        self.emitEvent = { [weak self] code, arg1, arg2, payload in
            guard let self = self, self.seqBox?.isAlive() ?? true else { return }
            self.emitHandler?(code, arg1, arg2, payload)
        }
    }

    /// Disarms event emission before UIKit teardown so .onDisappear or late async tasks cannot fire post-destroy.
    public func invalidate() {
        emitHandler = nil
    }
}

/// Container UIView that retains its child UIHostingController until destroy so unparented mounts do not
/// immediately deallocate the hosting controller, and orders cross-thread updates via nonisolated seqBox.
public final class AMSwiftUIHostContainerView: UIView {
    fileprivate var hostingController: UIViewController?
    fileprivate var configBox: AMSwiftUIConfigBox?
    fileprivate nonisolated let seqBox = AMSwiftUISeqBox()
}

public enum AMSwiftUIBridge {
    /// Register an opt-in SwiftUI view factory on a single AMUIKitViewController instance.
    /// Enforces exact UIKit child view-controller containment and main-thread config updates.
    @MainActor
    public static func register<Content: View>(
        on hostVC: AMUIKitViewController,
        kind: String,
        @ViewBuilder content: @escaping @MainActor (AMSwiftUIConfigBox) -> Content
    ) {
        hostVC.registerNativeViewKind(
            kind,
            create: { _, initialConfig, parentVC, emitObjC in
                return MainActor.assumeIsolated {
                    let container = AMSwiftUIHostContainerView(frame: .zero)
                    container.backgroundColor = .clear
                    let box = AMSwiftUIConfigBox(config: initialConfig ?? "", seqBox: container.seqBox) { code, arg1, arg2, payload in
                        emitObjC?(code, arg1, arg2, payload)
                    }
                    let hosting = UIHostingController(rootView: content(box))
                    hosting.view.backgroundColor = .clear
                    container.hostingController = hosting
                    container.configBox = box

                    // Exact §5.1 containment order: addChild -> insert view -> didMove(toParent:) when parented.
                    if let parent = parentVC {
                        parent.addChild(hosting)
                    }
                    hosting.view.frame = container.bounds
                    hosting.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                    container.addSubview(hosting.view)
                    if let parent = parentVC {
                        hosting.didMove(toParent: parent)
                    }
                    return container
                }
            },
            update: { view, newConfig in
                guard let container = view as? AMSwiftUIHostContainerView,
                      let mySeq = container.seqBox.nextIfAlive() else { return }
                let cfg = newConfig ?? ""
                let weakBox = AMSwiftUIWeakContainerBox(container)
                let applyOnMain: @Sendable () -> Void = {
                    MainActor.assumeIsolated {
                        guard let c = weakBox.container,
                              c.seqBox.isCurrentAndAlive(mySeq),
                              let box = c.configBox else { return }
                        box.config = cfg
                    }
                }
                if Thread.isMainThread {
                    applyOnMain()
                } else {
                    // Marshal the full read+update onto the main queue so background threads never race
                    // against destroy or clobber a newer main-thread config.
                    DispatchQueue.main.async(execute: applyOnMain)
                }
            },
            destroy: { view in
                guard let container = view as? AMSwiftUIHostContainerView else { return }
                container.seqBox.markDestroyed()
                let strongBox = AMSwiftUIStrongContainerBox(container)
                let teardownOnMain: @Sendable () -> Void = {
                    MainActor.assumeIsolated {
                        let c = strongBox.container
                        c.configBox?.invalidate()
                        c.configBox = nil
                        if let hosting = c.hostingController {
                            let hadParent = (hosting.parent != nil)
                            if hadParent {
                                hosting.willMove(toParent: nil)
                            }
                            hosting.view.removeFromSuperview()
                            if hadParent {
                                hosting.removeFromParent()
                            }
                            c.hostingController = nil
                        }
                    }
                }
                if Thread.isMainThread {
                    teardownOnMain()
                } else {
                    DispatchQueue.main.async(execute: teardownOnMain)
                }
            }
        )
    }
}
#endif
