import AppKit
import StarlingCore

enum ScriptError: Error {
    case notAuthorized
    case failed(Int, String)
}

enum PlayerCommand {
    case playPause, next, previous
    case seek(TimeInterval)

    var appleScriptVerb: String {
        switch self {
        case .playPause: "playpause"
        case .next: "next track"
        case .previous: "previous track"
        case .seek(let seconds): String(format: "set player position to %.2f", seconds)
        }
    }
}

final class ScriptBridge: @unchecked Sendable {
    private let queue = DispatchQueue(label: "starling.applescript")
    private var compiled: [String: NSAppleScript] = [:]

    func isRunning(_ player: PlayerKind) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: player.bundleID).isEmpty
    }

    func info(_ player: PlayerKind, includeArtwork: Bool) async throws -> RawPlayerInfo? {
        guard isRunning(player) else { return nil }
        let result = try await run(infoScript(player, includeArtwork: includeArtwork))
        return RawPlayerInfo(descriptor: result)
    }

    func launchAndPlay(_ player: PlayerKind) async throws {
        _ = try await run("tell application \"\(player.appName)\" to play")
    }

    func send(_ command: PlayerCommand, to player: PlayerKind) async throws {
        guard isRunning(player) else { return }
        _ = try await run("tell application \"\(player.appName)\" to \(command.appleScriptVerb)")
    }

    private func run(_ source: String) async throws -> NSAppleEventDescriptor {
        try await withCheckedThrowingContinuation { cont in
            queue.async {
                let script = self.compiled[source] ?? NSAppleScript(source: source)!
                self.compiled[source] = script
                var error: NSDictionary?
                let result = script.executeAndReturnError(&error)
                if let error {
                    let code = error[NSAppleScript.errorNumber] as? Int ?? 0
                    let message = error[NSAppleScript.errorMessage] as? String ?? ""
                    cont.resume(throwing: code == -1743 ? ScriptError.notAuthorized : ScriptError.failed(code, message))
                } else {
                    cont.resume(returning: result)
                }
            }
        }
    }

    private func infoScript(_ player: PlayerKind, includeArtwork: Bool) -> String {
        let artwork: String
        switch player {
        case .spotify:
            artwork = "set art to artwork url of t"
        case .music:
            artwork = includeArtwork ? "try\nset art to raw data of artwork 1 of t\nend try" : ""
        }
        return """
        tell application "\(player.appName)"
            set ps to player state as string
            if ps is "stopped" then return {ps, "", "", "", 0, 0, missing value}
            set t to current track
            set art to missing value
            \(artwork)
            return {ps, name of t, artist of t, album of t, duration of t, player position, art}
        end tell
        """
    }
}

private extension RawPlayerInfo {
    init?(descriptor d: NSAppleEventDescriptor) {
        guard d.numberOfItems == 7, let state = d.atIndex(1)?.stringValue else { return nil }
        var url: String?
        var data: Data?
        if let art = d.atIndex(7) {
            switch art.descriptorType {
            case typeType: break
            case typeUnicodeText, typeUTF8Text: url = art.stringValue
            default: data = art.data
            }
        }
        self.init(
            state: state,
            title: d.atIndex(2)?.stringValue ?? "",
            artist: d.atIndex(3)?.stringValue ?? "",
            album: d.atIndex(4)?.stringValue ?? "",
            duration: d.atIndex(5)?.doubleValue ?? 0,
            position: d.atIndex(6)?.doubleValue ?? 0,
            artworkURL: url,
            artworkData: data
        )
    }
}
