import AppKit
import Observation
import os
import StarlingCore
import SwiftUI

let lockLog = Logger(subsystem: "app.starling.mac", category: "lock")

@MainActor
@Observable
final class LockUI {
    var isFull = false
}

private final class LockHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        lockLog.notice("lock click at \(NSStringFromPoint(event.locationInWindow), privacy: .public)")
        super.mouseDown(with: event)
    }
}

private final class LockPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class LockScreenController {
    private let model: NowPlaying
    private let ui = LockUI()
    private let card: LockPanel
    private let full: LockPanel
    private let space: LockScreenSpace?

    static let widgetSize = CGSize(width: 400, height: 132)
    private static let fade: TimeInterval = 0.35

    init(model: NowPlaying, ambient: Ambient) {
        self.model = model
        card = Self.makePanel()
        full = Self.makePanel()
        space = LockScreenSpace()
        card.contentView = LockHostingView(rootView: LockCard(model: model) { [weak self] in self?.setFull(true) }.environment(ambient))
        full.contentView = LockHostingView(rootView: LockFull(model: model, ui: ui) { [weak self] in self?.setFull(false) }.environment(ambient))
    }

    private static func makePanel() -> LockPanel {
        let panel = LockPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        return panel
    }

    func start() {
        guard let space else {
            lockLog.error("SkyLight unavailable; lock screen widget disabled")
            return
        }
        card.setFrame(widgetFrame(), display: false)
        full.setFrame(screen?.frame ?? .zero, display: false)
        for panel in [card, full] {
            panel.orderFrontRegardless()
            space.adopt(panel)
            panel.orderOut(nil)
        }
        let center = DistributedNotificationCenter.default()
        center.addObserver(forName: .init("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.locked() }
        }
        center.addObserver(forName: .init("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.unlocked() }
        }
    }

    private var screen: NSScreen? { NSScreen.screens.first }

    private func widgetFrame() -> CGRect {
        guard let frame = screen?.frame else { return .zero }
        let s = Self.widgetSize
        return CGRect(x: frame.midX - s.width / 2, y: frame.minY + frame.height * 0.62 - s.height, width: s.width, height: s.height)
    }

    func locked() {
        ui.isFull = false
        full.orderOut(nil)
        card.setFrame(widgetFrame(), display: true)
        card.alphaValue = 1
        card.orderFrontRegardless()
        Task {
            await model.refreshAll()
            try? await Task.sleep(for: .seconds(1))
            lockLog.notice("screen locked; playing=\(self.model.snapshot != nil, privacy: .public) onscreen=\(Self.isOnScreen(self.card), privacy: .public)")
        }
    }

    func unlocked() {
        lockLog.notice("screen unlocked")
        ui.isFull = false
        card.orderOut(nil)
        full.orderOut(nil)
    }

    func setFull(_ isFull: Bool) {
        lockLog.notice("lock widget tapped; full=\(isFull, privacy: .public)")
        let (incoming, outgoing) = isFull ? (full, card) : (card, full)
        if isFull {
            full.setFrame(screen?.frame ?? .zero, display: false)
            ui.isFull = true
        }
        incoming.alphaValue = 0
        incoming.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Self.fade
            incoming.animator().alphaValue = 1
            outgoing.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                outgoing.orderOut(nil)
                if !isFull { self?.ui.isFull = false }
            }
        }
    }

    private static func isOnScreen(_ panel: NSPanel) -> Bool {
        let info = CGWindowListCopyWindowInfo([.optionIncludingWindow], CGWindowID(panel.windowNumber)) as? [[String: Any]]
        return info?.first?[kCGWindowIsOnscreen as String] as? Bool ?? false
    }

    func snapshot(to url: URL) throws {
        let panel = full.isVisible ? full : card
        guard let view = panel.contentView, let layer = view.layer else { return }
        let scale = panel.backingScaleFactor
        let size = view.bounds.size
        guard let ctx = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        ctx.translateBy(x: 0, y: size.height * scale)
        ctx.scaleBy(x: scale, y: -scale)
        layer.render(in: ctx)
        guard let image = ctx.makeImage() else { return }
        try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: url)
    }
}
