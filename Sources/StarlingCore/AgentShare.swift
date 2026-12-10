import Foundation

/// Mirrors Raphael's `SessionShare`: the receiving agent pulls the session through
/// Raphael's `session_context` tool, so no transcript text is pasted.
public enum AgentShare {
    public static let tool = "session_context"
    public static let idLength = 12

    public static func reference(_ sessionID: String) -> String {
        "s:" + sessionID.prefix(idLength)
    }

    public static func prompt(sessionID: String) -> String {
        let id = reference(sessionID)
        return "Continue from another agent's session recorded in Raphael. Call the raphael MCP tool \(tool) with id \"\(id)\" (if the tool is unavailable, run `raphael context \(id)`). Summarise where that session stands, then wait for my instructions."
    }

    public enum Target: String, CaseIterable, Identifiable, Sendable {
        case claude, codex

        public var id: String { rawValue }

        public var name: String {
            switch self {
            case .claude: "Claude Code"
            case .codex: "Codex"
            }
        }

        public func executable(home: String = NSHomeDirectory(),
                               fileExists: (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) }) -> String? {
            let local: [String] = switch self {
            case .claude: ["\(home)/.local/bin/claude", "\(home)/.claude/local/claude"]
            case .codex: ["\(home)/.local/bin/codex"]
            }
            let shared = ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "\(home)/.npm-global/bin", "\(home)/node_modules/.bin"]
                .map { "\($0)/\(rawValue)" }
            return (local + shared).first(where: fileExists)
        }
    }

    /// A Terminal `.command` script that opens the agent in the session's folder and removes itself.
    public static func launchScript(executable: String, cwd: String?) -> String {
        let enter = cwd.map { "cd \(quote($0)) || exit 1\n" } ?? ""
        return "#!/bin/zsh -l\nrm -f -- \"$0\"\n\(enter)exec \(quote(executable))\n"
    }

    static func quote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
