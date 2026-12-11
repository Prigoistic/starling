import AppKit
import Carbon.HIToolbox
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
    var isSearching = false
    @ObservationIgnored var setSearching: (Bool) -> Void = { _ in }

    func collapsedZone(idle: Bool) -> CGSize {
        if collapsedPage == .agents { return layout.agentCompactSize }
        return idle ? layout.idleSize : layout.compactSize
    }
}

private final class NotchPanel: NSPanel {
    var acceptsKeys = false
    override var canBecomeKey: Bool { acceptsKeys }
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
    private let search = RaphaelSearchModel()
    private var hotKey: HotKey?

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
        panel.contentView = NSHostingView(rootView: NotchView(model: model, ui: ui, search: search).environment(ambient).environment(agents))
        ui.setSearching = { [weak self] in self?.setSearching($0) }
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
        monitors.append(NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { if self?.ui.isSearching == true { self?.setSearching(false) } }
        } as Any)
        hotKey = HotKey(keyCode: kVK_Space, modifiers: cmdKey | shiftKey) { [weak self] in
            MainActor.assumeIsolated { self?.setSearching(!(self?.ui.isSearching ?? true)) }
        }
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
        let search = ui.layout.searchSize(rows: RaphaelSearch.resultLimit)
        let size = CGSize(width: max(ui.layout.expandedSize.width, search.width), height: max(ui.layout.expandedSize.height, search.height))
        panel.setFrame(ui.layout.frame(for: CGSize(width: size.width + 40, height: size.height + 20), screenFrame: screenFrame), display: true)
    }

    func setSearching(_ searching: Bool) {
        guard searching != ui.isSearching else { return }
        if searching {
            search.reset()
            ui.isSearching = true
            setExpanded(true, page: ui.collapsedPage)
            panel.acceptsKeys = true
            panel.makeKeyAndOrderFront(nil)
        } else {
            ui.isSearching = false
            panel.acceptsKeys = false
            panel.resignKey()
            trackHover()
            if !ui.isExpanded { panel.ignoresMouseEvents = true }
        }
    }

    private func trackHover() {
        guard !ui.isSearching else { return }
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

    func debugQuery(_ text: String) {
        (panel.firstResponder as? NSTextView)?.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
    }

    func snapshot(to url: URL) throws {
        guard let view = panel.contentView, let layer = view.layer else { return }
        let scale = panel.backingScaleFactor
        guard let context = CGContext(data: nil, width: Int(view.bounds.width * scale), height: Int(view.bounds.height * scale),
                                      bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        context.translateBy(x: 0, y: view.bounds.height * scale)
        context.scaleBy(x: scale, y: -scale)
        layer.render(in: context)
        guard let image = context.makeImage() else { return }
        try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: url)
    }
}
