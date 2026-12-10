import AppKit
import Observation
import os
import StarlingCore

@MainActor
@Observable
final class Agents {
    static let changedNotification = Notification.Name("app.raphael.liveSessionsChanged")
    static let feedURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Raphael/live-sessions.json")

    private(set) var roster: [TrackedAgent] = []
    private(set) var now = Date.now
    private(set) var shareTargets: [(target: AgentShare.Target, executable: String)] = []
    @ObservationIgnored private var attentionTask: Task<Void, Never>?
    @ObservationIgnored private var publisherPID: Int32?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var pruneTask: Task<Void, Never>?

    var working: Int { roster.filter { $0.status == .live(.working) }.count }
    var waiting: Int { roster.filter { $0.status == .live(.waiting) || $0.status == .live(.stuck) }.count }

    var needingAttention: Int {
        roster.filter { $0.needsAttention(at: now) }.count
    }

    func start() {
        observers.append(DistributedNotificationCenter.default().addObserver(forName: Self.changedNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.reload() }
        })
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let pid = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
            MainActor.assumeIsolated {
                guard let self, pid == self.publisherPID else { return }
                self.publisherPID = nil
                self.apply([])
            }
        })
        reload()
    }

    func reveal(_ agent: TrackedAgent) {
        guard let raw = agent.session.revealURL, let url = URL(string: raw) else { return }
        NSWorkspace.shared.open(url)
    }

    func share(_ agent: TrackedAgent, with target: AgentShare.Target, executable: String) {
        guard let sessionID = agent.session.sessionID,
              let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(AgentShare.prompt(sessionID: sessionID), forType: .string)
        let script = FileManager.default.temporaryDirectory.appendingPathComponent("starling-share-\(UUID().uuidString).command")
        let cwd = agent.session.cwd.flatMap { FileManager.default.fileExists(atPath: $0) ? $0 : nil }
        guard FileManager.default.createFile(atPath: script.path, contents: Data(AgentShare.launchScript(executable: executable, cwd: cwd).utf8),
                                             attributes: [.posixPermissions: 0o700]) else { return }
        NSWorkspace.shared.open([script], withApplicationAt: terminal, configuration: NSWorkspace.OpenConfiguration())
    }

    private func reload() {
        guard let data = try? Data(contentsOf: Self.feedURL), let feed = try? AgentFeed.decode(data), kill(feed.publisherPID, 0) == 0 else {
            publisherPID = nil
            apply([])
            return
        }
        publisherPID = feed.publisherPID
        shareTargets = AgentShare.Target.allCases.compactMap { target in target.executable().map { (target, $0) } }
        apply(feed.sessions)
    }

    private func apply(_ sessions: [AgentSession]) {
        let next = AgentRoster.merge(roster, with: sessions, at: .now)
        if next != roster {
            Logger(subsystem: "app.starling.mac", category: "agents").notice("agents working=\(next.filter { $0.status == .live(.working) }.count) total=\(next.count)")
            roster = next
        }
        now = .now
        schedulePrune()
        scheduleAttentionExpiry()
    }

    private func scheduleAttentionExpiry() {
        attentionTask?.cancel()
        let expiries = roster.filter { $0.needsAttention(at: now) }.map { $0.since.addingTimeInterval(TrackedAgent.attentionWindow) }
        guard let next = expiries.min() else { return }
        attentionTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(next.timeIntervalSinceNow + 0.05))
            guard let self, !Task.isCancelled else { return }
            self.now = .now
            self.scheduleAttentionExpiry()
        }
    }

    private func schedulePrune() {
        pruneTask?.cancel()
        guard roster.contains(where: { if case .done = $0.status { true } else { false } }) else { return }
        pruneTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(AgentRoster.doneLinger + 0.1))
            guard let self, !Task.isCancelled else { return }
            self.roster = AgentRoster.pruned(self.roster, at: .now)
            self.schedulePrune()
        }
    }
}
