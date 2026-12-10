import AppKit
import Observation
import os
import StarlingCore
import SwiftUI

struct CoverChange: Equatable {
    static let side = 10

    var from: [NSColor]
    var to: [NSColor]
    var startedAt: Date
}

struct LastPlayed: Codable, Equatable {
    static let key = "lastPlayed"

    var player: PlayerKind
    var title: String
    var artist: String

    static func load() -> LastPlayed? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(LastPlayed.self, from: $0) }
    }
}

enum Display: Equatable {
    case idle
    case needsPermission(PlayerKind)
    case playing(Snapshot)

    var kind: String {
        switch self {
        case .idle: "idle"
        case .needsPermission(let p): "needsPermission \(p.appName)"
        case .playing(let s): s.state == .playing ? "playing" : "paused"
        }
    }
}

@MainActor
@Observable
final class NowPlaying {
    private(set) var display: Display = .idle {
        didSet {
            guard display.kind != oldValue.kind else { return }
            Logger(subsystem: "app.starling.mac", category: "player").notice("display \(self.display.kind, privacy: .public)")
        }
    }
    private(set) var artwork: NSImage?
    private(set) var tint: Color = Palette.primary
    private(set) var coverChange: CoverChange?
    private(set) var lastPlayed = LastPlayed.load() {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(lastPlayed), forKey: LastPlayed.key) }
    }
    let installed = PlayerKind.allCases.filter { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0.bundleID) != nil }

    private let bridge = ScriptBridge()
    private var snapshots: [PlayerKind: Snapshot] = [:]
    private var denied: Set<PlayerKind> = []
    private var artworkTrackID: String?
    private var observers: [NSObjectProtocol] = []

    var snapshot: Snapshot? {
        if case .playing(let s) = display { return s }
        return nil
    }

    func start() {
        let distributed = DistributedNotificationCenter.default()
        for player in PlayerKind.allCases {
            observers.append(distributed.addObserver(forName: .init(player.changeNotification), object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in await self?.refresh(player) }
            })
        }
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            observers.append(workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                guard let player = PlayerKind.allCases.first(where: { $0.bundleID == app?.bundleIdentifier }) else { return }
                Task { @MainActor in await self?.refresh(player) }
            })
        }
        Task { await refreshAll() }
    }

    func refreshAll() async {
        for player in PlayerKind.allCases { await refresh(player) }
    }

    func refresh(_ player: PlayerKind) async {
        do {
            var raw = try await bridge.info(player, includeArtwork: false)
            if player == .music, let r = raw, trackID(r) != artworkTrackID {
                raw = try await bridge.info(player, includeArtwork: true)
            }
            denied.remove(player)
            snapshots[player] = raw.flatMap { Snapshot(raw: $0, player: player, at: .now) }
        } catch ScriptError.notAuthorized {
            denied.insert(player)
            snapshots[player] = nil
        } catch {
            snapshots[player] = nil
        }
        publish()
    }

    func perform(_ command: PlayerCommand) {
        guard let current = snapshot else { return }
        if case .playPause = command {
            var optimistic = current
            optimistic.position = current.position(at: .now)
            optimistic.capturedAt = .now
            optimistic.state = current.state == .playing ? .paused : .playing
            snapshots[current.player] = optimistic
            publish()
        }
        Task {
            do {
                try await bridge.send(command, to: current.player)
                if case .seek = command { await refresh(current.player) }
            } catch {
                await refresh(current.player)
            }
        }
    }

    func resume(_ player: PlayerKind) {
        Logger(subsystem: "app.starling.mac", category: "player").notice("resume \(player.appName, privacy: .public)")
        Task {
            do {
                try await bridge.launchAndPlay(player)
            } catch ScriptError.notAuthorized {
                denied.insert(player)
                publish()
            } catch {}
        }
    }

    private func trackID(_ raw: RawPlayerInfo) -> String {
        Track(title: raw.title, artist: raw.artist, album: raw.album, duration: 0, artwork: nil).id
    }

    private func publish() {
        if let active = activeSnapshot(Array(snapshots.values)) {
            display = .playing(active)
            let last = LastPlayed(player: active.player, title: active.track.title, artist: active.track.artist)
            if last != lastPlayed { lastPlayed = last }
            if active.track.id != artworkTrackID {
                artworkTrackID = active.track.id
                loadArtwork(active.track)
            }
        } else if let player = denied.sorted(by: { $0.rawValue < $1.rawValue }).first {
            display = .needsPermission(player)
        } else {
            display = .idle
        }
    }

    private func loadArtwork(_ track: Track) {
        Task {
            let image: NSImage? = switch track.artwork {
            case .data(let data): NSImage(data: data)
            case .url(let url): try? await NSImage(data: URLSession.shared.data(from: url).0)
            case nil: nil
            }
            guard artworkTrackID == track.id else { return }
            if let old = artwork, let image {
                coverChange = CoverChange(from: old.mosaic(side: CoverChange.side), to: image.mosaic(side: CoverChange.side), startedAt: .now)
            }
            artwork = image
            tint = image.map { Color(nsColor: $0.accentColor) } ?? Palette.primary
        }
    }
}
