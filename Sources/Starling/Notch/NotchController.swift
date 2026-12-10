import AppKit
import Observation
import StarlingCore
import SwiftUI

@MainActor
@Observable
final class NotchUI {
    var layout = NotchLayout(notchWidth: 190, notchHeight: 32, hasHardwareNotch: false)
    var isExpanded = false
    var collapsedPage = NotchPage.primary
    var expandedPage = NotchPage.primary

    func collapsedZone(idle: Bool) -> CGSize {
        if collapsedPage == .agents { return layout.agentCompactSize }
        return idle ? layout.idleSize : layout.compactSize
    }
}

private final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class NotchController {
    private let model: NowPlaying
    private let agents: Agents
    private let ui = NotchUI()
    private var rotationTask: Task<Void, Never>?
    private let panel: NotchPanel
    private var screenFrame: CGRect = .zero
    private var monitors: [Any] = []

    init(model: NowPlaying, ambient: Ambient, agents: Agents) {
        self.model = model
        self.agents = agents
        panel = NotchPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.acceptsMouseMovedEvents = true
        panel.isMovable = false
        panel.contentView = NSHostingView(rootView: NotchView(model: model, ui: ui).environment(ambient).environment(agents))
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
        trackPages()
    }

    private func trackPages() {
        withObservationTracking {
            updateCollapsedPage()
        } onChange: { [weak self] in
            Task { @MainActor in self?.trackPages() }
        }
    }

    private func updateCollapsedPage() {
        let now = Date.now
        let hasMusic = model.snapshot != nil
        _ = agents.now
        let page = NotchPage.collapsed(hasMusic: hasMusic, agents: agents.roster, at: now)
        if ui.collapsedPage != page { ui.collapsedPage = page }
        rotationTask?.cancel()
        guard hasMusic, !agents.roster.isEmpty else { return }
        let next = (now.timeIntervalSinceReferenceDate / NotchPage.rotation).rounded(.down) * NotchPage.rotation + NotchPage.rotation
        rotationTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(next - Date.now.timeIntervalSinceReferenceDate + 0.05))
            guard !Task.isCancelled else { return }
            self?.updateCollapsedPage()
        }
    }

    private func place() {
        let screen = NSScreen.screens.first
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
        let zone = ui.isExpanded ? ui.layout.expandedSize : ui.collapsedZone(idle: model.display == .idle)
        let inside = ui.layout.frame(for: zone, screenFrame: screenFrame).insetBy(dx: -4, dy: -4).contains(NSEvent.mouseLocation)
        guard inside != ui.isExpanded else { return }
        setExpanded(inside, page: ui.collapsedPage)
    }

    func setExpanded(_ expanded: Bool, page: NotchPage) {
        if expanded { ui.expandedPage = agents.roster.isEmpty ? .primary : page }
        ui.isExpanded = expanded
        panel.ignoresMouseEvents = !expanded
        if expanded { Task { await model.refreshAll() } }
    }

    func snapshot(to url: URL) throws {
        guard let view = panel.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}
