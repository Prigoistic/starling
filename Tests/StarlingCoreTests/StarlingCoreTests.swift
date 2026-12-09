import Foundation
import Testing
@testable import StarlingCore

private let t0 = Date(timeIntervalSince1970: 1_000)

private func snap(_ player: PlayerKind, _ state: PlaybackState, at offset: TimeInterval) -> Snapshot {
    Snapshot(
        player: player,
        state: state,
        track: Track(title: "t", artist: "a", album: "b", duration: 200, artwork: nil),
        position: 10,
        capturedAt: t0.addingTimeInterval(offset)
    )
}

@Test func spotifyDurationIsMilliseconds() throws {
    let raw = RawPlayerInfo(state: "playing", title: "Song", artist: "A", album: "B", duration: 215_000, position: 12.5, artworkURL: "https://i.scdn.co/image/x")
    let s = try #require(Snapshot(raw: raw, player: .spotify, at: t0))
    #expect(s.track.duration == 215)
    #expect(s.track.artwork == .url(URL(string: "https://i.scdn.co/image/x")!))
}

@Test func musicDurationIsSeconds() throws {
    let raw = RawPlayerInfo(state: "paused", title: "Song", artist: "A", album: "B", duration: 215, position: 3, artworkData: Data([1, 2]))
    let s = try #require(Snapshot(raw: raw, player: .music, at: t0))
    #expect(s.track.duration == 215)
    #expect(s.state == .paused)
    #expect(s.track.artwork == .data(Data([1, 2])))
}

@Test(arguments: ["stopped", "garbage"])
func unusableStatesProduceNoSnapshot(state: String) {
    let raw = RawPlayerInfo(state: state, title: "Song", artist: "A", album: "B", duration: 1, position: 0)
    #expect(Snapshot(raw: raw, player: .music, at: t0) == nil)
}

@Test func emptyTitleProducesNoSnapshot() {
    let raw = RawPlayerInfo(state: "playing", title: "", artist: "", album: "", duration: 0, position: 0)
    #expect(Snapshot(raw: raw, player: .spotify, at: t0) == nil)
}

@Test func playingBeatsMoreRecentPaused() {
    let playing = snap(.spotify, .playing, at: 0)
    let paused = snap(.music, .paused, at: 50)
    #expect(activeSnapshot([paused, playing]) == playing)
}

@Test func mostRecentWinsAmongEqualStates() {
    let old = snap(.spotify, .paused, at: 0)
    let new = snap(.music, .paused, at: 5)
    #expect(activeSnapshot([new, old]) == new)
    #expect(activeSnapshot([]) == nil)
}

@Test func positionAdvancesOnlyWhilePlaying() {
    #expect(snap(.spotify, .playing, at: 0).position(at: t0.addingTimeInterval(5)) == 15)
    #expect(snap(.spotify, .paused, at: 0).position(at: t0.addingTimeInterval(5)) == 10)
    #expect(snap(.spotify, .playing, at: 0).position(at: t0.addingTimeInterval(500)) == 200)
}

@Test func hardwareNotchMeasuredFromAuxiliaryAreas() {
    let l = NotchLayout(screenWidth: 1512, leftAuxWidth: 662, rightAuxWidth: 662, safeTop: 32, menuBarHeight: 37)
    #expect(l.hasHardwareNotch)
    #expect(l.notchWidth == 188)
    #expect(l.compactSize == CGSize(width: 188 + 2 * 46, height: 32))
}

@Test func noNotchFallsBackToPill() {
    let l = NotchLayout(screenWidth: 1920, leftAuxWidth: nil, rightAuxWidth: nil, safeTop: 0, menuBarHeight: 24)
    #expect(!l.hasHardwareNotch)
    #expect(l.notchWidth == NotchLayout.fallbackSize.width)
    #expect(l.notchHeight == 32)
}

@Test func framesHugTopCentre() {
    let l = NotchLayout(notchWidth: 200, notchHeight: 32, hasHardwareNotch: true)
    let f = l.frame(for: l.expandedSize, screenFrame: CGRect(x: 0, y: 0, width: 1000, height: 800))
    #expect(f.maxY == 800)
    #expect(f.midX == 500)
    #expect(f.width == NotchLayout.expandedWidth)
}

private func density(_ g: CellGrid, columns: Range<Int>) -> Double {
    var alive = 0
    for r in 0..<g.rows { for c in columns where g[r, c] { alive += 1 } }
    return Double(alive) / Double(g.rows * columns.count)
}

@Test func automatonIsDenseBehindPlayheadAndSparseAhead() {
    var g = CellGrid(rows: 4, columns: 72)
    var rng = SplitMix64(seed: 7)
    for _ in 0..<40 { g.step(progress: 0.5, using: &rng) }
    #expect(density(g, columns: 0..<36) > 0.3)
    #expect(density(g, columns: 37..<72) < 0.1)
}

@Test func automatonClearsAheadAfterSeekingBack() {
    var g = CellGrid(rows: 4, columns: 72)
    var rng = SplitMix64(seed: 3)
    for _ in 0..<40 { g.step(progress: 1, using: &rng) }
    for _ in 0..<20 { g.step(progress: 0.1, using: &rng) }
    #expect(density(g, columns: 20..<72) < 0.1)
}

@Test func automatonIsDeterministicForASeed() {
    var a = CellGrid(rows: 4, columns: 30), b = a
    var ra = SplitMix64(seed: 9), rb = SplitMix64(seed: 9)
    for _ in 0..<10 { a.step(progress: 0.4, using: &ra); b.step(progress: 0.4, using: &rb) }
    #expect(a == b)
}

@Test(arguments: [(-0.5, 0), (0.0, 0), (0.5, 36), (1.0, 71), (2.0, 71)])
func playheadClampsToGrid(progress: Double, column: Int) {
    #expect(CellGrid(rows: 4, columns: 72).playheadColumn(progress: progress) == column)
}

@Test func ambientPolicyFollowsToggleAndPower() {
    let all = AmbientPolicy(enabled: true, lowPowerMode: false, onBattery: false)
    #expect(all.spill && all.dissolve && all.ripple && all.idleLife)

    let battery = AmbientPolicy(enabled: true, lowPowerMode: false, onBattery: true)
    #expect(battery.spill && battery.dissolve && battery.ripple && !battery.idleLife)

    for off in [AmbientPolicy(enabled: false, lowPowerMode: false, onBattery: false), AmbientPolicy(enabled: true, lowPowerMode: true, onBattery: false)] {
        #expect(!off.spill && !off.dissolve && !off.ripple && !off.idleLife)
    }
}

@Test func rippleTravelsOutwardFromOriginThenEnds() {
    var g = CellGrid(rows: 4, columns: 20)
    var rng = SplitMix64(seed: 1)
    g.startRipple(at: 10)
    g.step(progress: 0, using: &rng)
    #expect((0..<4).allSatisfy { g[$0, 10] })
    g.step(progress: 0, using: &rng)
    #expect((0..<4).allSatisfy { g[$0, 9] && g[$0, 11] })
    g.step(progress: 0, using: &rng)
    #expect((0..<4).allSatisfy { g[$0, 8] && g[$0, 12] })
    for _ in 0..<20 { g.step(progress: 0, using: &rng) }
    #expect(g.ripple == nil)
}

@Test func sporesSpawnRoughlyEveryTwoSecondsAndAllDieOut() {
    var field = SporeField(rows: 6)
    var rng = SplitMix64(seed: 11)
    var spawned = 0
    for _ in 0..<1600 {
        field.step(spawning: true, using: &rng)
        spawned += field.spores.filter { $0.hop == 0 }.count
    }
    #expect((70...130).contains(spawned))
    for _ in 0...SporeField.lifeRange.upperBound { field.step(spawning: false, using: &rng) }
    #expect(field.spores.isEmpty)
}

@Test func sporeFadesAsItHops() {
    let fresh = Spore(side: .left, row: 0, hop: 0, life: 5)
    var old = fresh
    old.hop = 5
    #expect(fresh.opacity == 1)
    #expect(old.opacity < 0.2)
}

@Test func idleLifeNeverStaysDeadOrFrozen() {
    var rng = SplitMix64(seed: 5)
    var life = LifeGrid(rows: 4, columns: 3, using: &rng)
    var frozenRun = 0
    var last = life.cells
    for _ in 0..<500 {
        life.step(using: &rng)
        #expect(life.cells.contains(true))
        frozenRun = life.cells == last ? frozenRun + 1 : 0
        #expect(frozenRun <= LifeGrid.patience)
        last = life.cells
    }
}

@Test func dissolveStartsOnOldCoverAndEndsOnNewOne() {
    var rng = SplitMix64(seed: 2)
    let d = Dissolve(side: 10, using: &rng)
    for i in 0..<100 {
        #expect(d.outgoing(i, at: 0) == .init(offset: 0, alpha: 1))
        #expect(d.incoming(i, at: 0).alpha == 0)
        #expect(d.outgoing(i, at: Dissolve.duration).alpha == 0)
        #expect(d.incoming(i, at: Dissolve.duration) == .init(offset: 0, alpha: 1))
    }
}

@Test func cpuUsageIsBusyShareOfElapsedTicks() {
    #expect(CPUTicks(busy: 150, total: 1200).usage(since: CPUTicks(busy: 100, total: 1000)) == 0.25)
    #expect(CPUTicks(busy: 100, total: 1000).usage(since: CPUTicks(busy: 100, total: 1000)) == 0)
}

@Test func busiestProcessesRanksByCPUDeltaAndSkipsNewOrIdlePIDs() {
    let before: [Int32: ProcessSample] = [1: .init(name: "a", cpuNanos: 0), 2: .init(name: "b", cpuNanos: 0), 3: .init(name: "c", cpuNanos: 5)]
    let after: [Int32: ProcessSample] = [1: .init(name: "a", cpuNanos: 100), 2: .init(name: "b", cpuNanos: 300), 3: .init(name: "c", cpuNanos: 5), 4: .init(name: "new", cpuNanos: 900)]
    let top = busiestProcesses(previous: before, current: after, elapsedNanos: 1000, limit: 3)
    #expect(top == [ProcessLoad(pid: 2, name: "b", percent: 30), ProcessLoad(pid: 1, name: "a", percent: 10)])
}

@Test(arguments: [1, 7, 42]) func runnerNeverHitsAnObstacleAndKeepsExploring(seed: UInt64) {
    var rng = SplitMix64(seed: seed)
    var runner = Runner(columns: 60, using: &rng)
    var jumps = 0, pecks = 0, last = runner.activity
    for _ in 0..<20_000 {
        runner.step(using: &rng)
        #expect(!runner.collides)
        if runner.activity != last {
            if case .jumping(0) = runner.activity { jumps += 1 }
            if case .pecking = runner.activity, case .running = last { pecks += 1 }
            last = runner.activity
        }
    }
    #expect(jumps > 300)
    #expect(pecks > 20)
}
