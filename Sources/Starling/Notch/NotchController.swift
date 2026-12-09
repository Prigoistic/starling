import AppKit
import Observation
import StarlingCore
import SwiftUI

@MainActor
@Observable
final class NotchUI {
    var layout = NotchLayout(notchWidth: 190, notchHeight: 32, hasHardwareNotch: false)
    var isExpanded = false
}

private final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class NotchController {
    private let model: NowPlaying
    private let ui = NotchUI()
    private let panel: NotchPanel
    private var screenFrame: CGRect = .zero
    private var monitors: [Any] = []

    init(model: NowPlaying, ambient: Ambient) {
        self.model = model
        panel = NotchPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.acceptsMouseMovedEvents = true
        panel.isMovable = false
        panel.contentView = NSHostingView(rootView: NotchView(model: model, ui: ui).environment(ambient))
    }

    func start() {
        place()
        panel.orderFrontRegardless()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.place() }
        }
        let handler: (NSEvent) -> Void = { [weak self] _ in
            MainActor.assumeIsolated { self?.trackHover() }
        }
        monitors.append(NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved, handler: handler) as Any)
        monitors.append(NSEvent.addLocalMonitorForEvents(matching: .mouseMoved) { handler($0); return $0 } as Any)
    }

    private func place() {
        let screen = NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.screens.first
        guard let screen else { return }
        screenFrame = screen.frame
        ui.layout = NotchLayout(
            screenWidth: screen.frame.width,
            leftAuxWidth: screen.auxiliaryTopLeftArea?.width,
            rightAuxWidth: screen.auxiliaryTopRightArea?.width,
            safeTop: screen.safeAreaInsets.top,
            menuBarHeight: screen.frame.maxY - screen.visibleFrame.maxY
        )
        let size = ui.layout.expandedSize
        panel.setFrame(ui.layout.frame(for: CGSize(width: size.width + 40, height: size.height + 20), screenFrame: screenFrame), display: true)
    }

    private func trackHover() {
        let hoverable: Bool = switch model.display {
        case .idle: false
        case .playing, .needsPermission: true
        }
        let zone = ui.isExpanded ? ui.layout.expandedSize : ui.layout.compactSize
        let inside = hoverable && ui.layout.frame(for: zone, screenFrame: screenFrame).insetBy(dx: -4, dy: -4).contains(NSEvent.mouseLocation)
        guard inside != ui.isExpanded else { return }
        ui.isExpanded = inside
        panel.ignoresMouseEvents = !inside
        if inside { Task { await model.refreshAll() } }
    }
}
