import AppKit
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = NowPlaying()
    private let ambient = Ambient()
    private let agents = Agents()
    private lazy var notch = NotchController(model: model, ambient: ambient, agents: agents)
    private lazy var lockScreen = LockScreenController(model: model, ambient: ambient)
    private var statusItem: NSStatusItem?
    private let loginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLogin), keyEquivalent: "")
    private let ambientItem = NSMenuItem(title: "Ambient Effects", action: #selector(toggleAmbient), keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        model.start()
        ambient.start()
        agents.start()
        notch.start()
        lockScreen.start()

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "bird.fill", accessibilityDescription: "Starling")
        let menu = NSMenu()
        ambientItem.target = self
        ambientItem.state = ambient.enabled ? .on : .off
        menu.addItem(ambientItem)
        loginItem.target = self
        menu.addItem(loginItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Starling", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
        statusItem = item
        syncLoginItem()
        if UserDefaults.standard.bool(forKey: "StarlingDebug") { listenForDebugCommands() }
    }

    private func listenForDebugCommands() {
        DistributedNotificationCenter.default().addObserver(forName: .init("app.starling.debug"), object: nil, queue: .main) { [weak self] note in
            guard let command = note.object as? String else { return }
            MainActor.assumeIsolated { self?.runDebug(command) }
        }
    }

    private func runDebug(_ command: String) {
        let parts = command.split(separator: " ", maxSplits: 1).map(String.init)
        switch parts.first {
        case "expand": notch.setExpanded(true, page: parts.count == 2 && parts[1] == "agents" ? .agents : .primary)
        case "collapse": notch.setExpanded(false, page: .primary)
        case "playPause": model.perform(.playPause)
        case "search": notch.setSearching(parts.count == 1 || parts[1] != "off")
        case "query" where parts.count == 2: notch.debugQuery(parts[1])
        case "snapshot" where parts.count == 2: try? notch.snapshot(to: URL(fileURLWithPath: parts[1]))
        case "lock" where parts.count == 2: lockScreen.setFull(parts[1] == "full")
        case "lock": lockScreen.locked()
        case "unlock": lockScreen.unlocked()
        case "lockshot" where parts.count == 2: try? lockScreen.snapshot(to: URL(fileURLWithPath: parts[1]))
        default: break
        }
    }

    @objc private func toggleAmbient() {
        ambient.enabled.toggle()
        ambientItem.state = ambient.enabled ? .on : .off
    }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled { try service.unregister() } else { try service.register() }
        } catch {
            NSAlert(error: error).runModal()
        }
        syncLoginItem()
    }

    private func syncLoginItem() {
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }
}

let app = NSApplication.shared
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
