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
    var cardOrigin: CGPoint = .zero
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
    private let panel: LockPanel
    private let space: LockScreenSpace?

    static let widgetSize = CGSize(width: 400, height: 132)

    init(model: NowPlaying, ambient: Ambient) {
        self.model = model
        panel = LockPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        space = LockScreenSpace()
        panel.acceptsMouseMovedEvents = true
        panel.contentView = LockHostingView(rootView: LockView(model: model, ui: ui) { [weak self] full in self?.setFull(full) }.environment(ambient))
    }

    func start() {
        guard let space else {
            lockLog.error("SkyLight unavailable; lock screen widget disabled")
            return
        }
        panel.setFrame(widgetFrame(), display: false)
        panel.orderFrontRegardless()
        space.adopt(panel)
        panel.orderOut(nil)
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
        panel.setFrame(widgetFrame(), display: true)
        panel.orderFrontRegardless()
        Task {
            await model.refreshAll()
            try? await Task.sleep(for: .seconds(1))
            lockLog.notice("screen locked; playing=\(self.model.snapshot != nil, privacy: .public) onscreen=\(self.isOnScreen, privacy: .public)")
        }
    }

    private var isOnScreen: Bool {
        let info = CGWindowListCopyWindowInfo([.optionIncludingWindow], CGWindowID(panel.windowNumber)) as? [[String: Any]]
        return info?.first?[kCGWindowIsOnscreen as String] as? Bool ?? false
    }

    func snapshot(to url: URL) throws {
        guard let view = panel.contentView else { return }
        guard let layer = view.layer else { return }
        let scale = panel.backingScaleFactor
        let size = view.bounds.size
        guard let ctx = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        ctx.translateBy(x: 0, y: size.height * scale)
        ctx.scaleBy(x: scale, y: -scale)
        layer.render(in: ctx)
        guard let image = ctx.makeImage() else { return }
        try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: url)
    }

    func unlocked() {
        lockLog.notice("screen unlocked")
        ui.isFull = false
        panel.orderOut(nil)
    }

    func setFull(_ full: Bool) {
        lockLog.notice("lock widget tapped; full=\(full, privacy: .public)")
        guard let frame = screen?.frame else { return }
        if full {
            let widget = widgetFrame()
            ui.cardOrigin = CGPoint(x: widget.minX - frame.minX, y: frame.maxY - widget.maxY)
            panel.setFrame(frame, display: true)
        }
        withAnimation(Motion.move) { ui.isFull = full } completion: { [weak self] in
            guard let self, !full else { return }
            self.ui.cardOrigin = .zero
            self.panel.setFrame(self.widgetFrame(), display: true)
        }
    }
}
