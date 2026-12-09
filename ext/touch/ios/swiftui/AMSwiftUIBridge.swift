// ext/touch/ios/swiftui/AMSwiftUIBridge.swift
// Opt-in SwiftUI UIHostingController escape hatch for AM_VIEW_NATIVE
// (ALIEN-UI-DESIGN §5.1). Lean UIKit builds need not link SwiftUI.

#if canImport(SwiftUI) && canImport(UIKit)
import SwiftUI
import UIKit

/// Main-thread observable config container shared with the hosted SwiftUI View.
@MainActor
public final class AMSwiftUIConfigBox: ObservableObject {
    @Published public var config: String
    public let emitEvent: (Int32, UInt32, Int32, String) -> Void

    public init(config: String, emitEvent: @escaping (Int32, UInt32, Int32, String) -> Void) {
        self.config = config
        self.emitEvent = emitEvent
    }
}

/// Container UIView that holds a weak reference to its child UIHostingController
/// so teardown runs exact willMove(toParent: nil) -> removeFromSuperview -> removeFromParent.
public final class AMSwiftUIHostContainerView: UIView {
    fileprivate weak var hostingController: UIViewController?
    fileprivate var configBox: AMSwiftUIConfigBox?
}

public enum AMSwiftUIBridge {
    /// Register an opt-in SwiftUI view factory on a single AMUIKitViewController instance.
    /// Enforces exact UIKit child view-controller containment and main-thread config updates.
    public static func register<Content: View>(
        on hostVC: AMUIKitViewController,
        kind: String,
        @ViewBuilder content: @escaping (AMSwiftUIConfigBox) -> Content
    ) {
        hostVC.registerNativeViewKind(
            kind,
            create: { _, initialConfig, parentVC, emitObjC in
                let box = MainActor.assumeIsolated {
                    AMSwiftUIConfigBox(config: initialConfig ?? "") { code, arg1, arg2, payload in
                        emitObjC?(code, arg1, arg2, payload)
                    }
                }
                let hosting = MainActor.assumeIsolated {
                    UIHostingController(rootView: content(box))
                }
                hosting.view.backgroundColor = .clear
                let container = AMSwiftUIHostContainerView(frame: .zero)
                container.backgroundColor = .clear
                container.hostingController = hosting
                container.configBox = box

                // Exact §5.1 containment order: addChild -> insert view -> didMove(toParent:)
                parentVC?.addChild(hosting)
                hosting.view.frame = container.bounds
                hosting.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                container.addSubview(hosting.view)
                hosting.didMove(toParent: parentVC)
                return container
            },
            update: { view, newConfig in
                guard let container = view as? AMSwiftUIHostContainerView,
                      let box = container.configBox else { return }
                let cfg = newConfig ?? ""
                let apply = {
                    MainActor.assumeIsolated {
                        box.config = cfg
                    }
                }
                if Thread.isMainThread {
                    apply()
                } else {
                    DispatchQueue.main.async(execute: apply)
                }
            },
            destroy: { view in
                guard let container = view as? AMSwiftUIHostContainerView else { return }
                container.configBox = nil
                if let hosting = container.hostingController {
                    // Exact §5.1 teardown order: willMove(nil) -> removeFromSuperview -> removeFromParent
                    hosting.willMove(toParent: nil)
                    hosting.view.removeFromSuperview()
                    hosting.removeFromParent()
                    container.hostingController = nil
                }
            }
        )
    }
}
#endif
