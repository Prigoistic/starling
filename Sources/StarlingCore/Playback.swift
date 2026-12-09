import Foundation

public enum PlayerKind: String, CaseIterable, Codable, Sendable {
    case spotify
    case music

    public var bundleID: String {
        switch self {
        case .spotify: "com.spotify.client"
        case .music: "com.apple.Music"
        }
    }

    public var appName: String {
        switch self {
        case .spotify: "Spotify"
        case .music: "Music"
        }
    }

    public var changeNotification: String {
        switch self {
        case .spotify: "com.spotify.client.PlaybackStateChanged"
        case .music: "com.apple.Music.playerInfo"
        }
    }
}

public enum PlaybackState: String, Sendable {
    case playing, paused, stopped
}

public enum Artwork: Equatable, Sendable {
    case url(URL)
    case data(Data)
}

public struct Track: Equatable, Sendable {
    public var title: String
    public var artist: String
    public var album: String
    public var duration: TimeInterval
    public var artwork: Artwork?

    public init(title: String, artist: String, album: String, duration: TimeInterval, artwork: Artwork?) {
        self.title = title
        self.artist = artist
        self.album = album
        self.duration = duration
        self.artwork = artwork
    }

    public var id: String { "\(title)\u{1F}\(artist)\u{1F}\(album)" }
}

public struct Snapshot: Equatable, Sendable {
    public var player: PlayerKind
    public var state: PlaybackState
    public var track: Track
    public var position: TimeInterval
    public var capturedAt: Date

    public init(player: PlayerKind, state: PlaybackState, track: Track, position: TimeInterval, capturedAt: Date) {
        self.player = player
        self.state = state
        self.track = track
        self.position = position
        self.capturedAt = capturedAt
    }

    public func position(at date: Date) -> TimeInterval {
        guard state == .playing else { return position }
        return min(track.duration, position + date.timeIntervalSince(capturedAt))
    }
}

public struct RawPlayerInfo: Equatable, Sendable {
    public var state: String
    public var title: String
    public var artist: String
    public var album: String
    public var duration: Double
    public var position: Double
    public var artworkURL: String?
    public var artworkData: Data?

    public init(state: String, title: String, artist: String, album: String, duration: Double, position: Double, artworkURL: String? = nil, artworkData: Data? = nil) {
        self.state = state
        self.title = title
        self.artist = artist
        self.album = album
        self.duration = duration
        self.position = position
        self.artworkURL = artworkURL
        self.artworkData = artworkData
    }
}

extension Snapshot {
    public init?(raw: RawPlayerInfo, player: PlayerKind, at date: Date) {
        guard let state = PlaybackState(rawValue: raw.state), state != .stopped, !raw.title.isEmpty else { return nil }
        let duration = player == .spotify ? raw.duration / 1000 : raw.duration
        let artwork: Artwork? = raw.artworkData.map(Artwork.data)
            ?? raw.artworkURL.flatMap(URL.init(string:)).map(Artwork.url)
        self.init(
            player: player,
            state: state,
            track: Track(title: raw.title, artist: raw.artist, album: raw.album, duration: duration, artwork: artwork),
            position: raw.position,
            capturedAt: date
        )
    }
}

public func activeSnapshot(_ snapshots: [Snapshot]) -> Snapshot? {
    snapshots.max { a, b in
        if (a.state == .playing) != (b.state == .playing) { return b.state == .playing }
        return a.capturedAt < b.capturedAt
    }
}
