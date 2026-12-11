import Foundation

public struct RaphaelHit: Decodable, Equatable, Identifiable, Sendable {
    public enum Kind: String, Decodable, Sendable {
        case conversation, memory, instruction
    }

    public let kind: Kind
    public let id: String
    public let title: String
    public let snippet: String
    public let agent: String?
    public let project: String?
    public let date: Date?
    public let open: URL
}

public enum RaphaelSearch {
    public static let resultLimit = 6

    public static func decode(_ data: Data) throws -> [RaphaelHit] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode([RaphaelHit].self, from: data)
    }

    public static func arguments(for query: String) -> [String] {
        ["search", query, "--json", "--limit", String(resultLimit)]
    }

    public static func executable(home: URL, path: String?, isExecutable: (String) -> Bool) -> URL? {
        let folders = [home.appendingPathComponent(".local/bin").path, "/opt/homebrew/bin", "/usr/local/bin"]
            + (path ?? "").split(separator: ":").map(String.init)
        return folders.lazy.map { URL(fileURLWithPath: $0).appendingPathComponent("raphael") }.first { isExecutable($0.path) }
    }

    public static func move(_ selection: Int, by step: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return min(max(selection + step, 0), count - 1)
    }
}
