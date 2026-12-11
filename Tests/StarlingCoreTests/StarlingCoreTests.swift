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
    #expect(all.dissolve && all.ripple && all.idleLife)

    let battery = AmbientPolicy(enabled: true, lowPowerMode: false, onBattery: true)
    #expect(battery.dissolve && battery.ripple && !battery.idleLife)

    for off in [AmbientPolicy(enabled: false, lowPowerMode: false, onBattery: false), AmbientPolicy(enabled: true, lowPowerMode: true, onBattery: false)] {
        #expect(!off.dissolve && !off.ripple && !off.idleLife)
    }
}

@Test func rippleFrontTravelsOutwardWithAFadingTailThenEnds() {
    var g = CellGrid(rows: 4, columns: 60)
    var rng = SplitMix64(seed: 1)
    g.startRipple(at: 30)
    for _ in 0..<4 { g.step(progress: 0, using: &rng) }
    let front = 4 * Ripple.speed
    let ripple = try! #require(g.ripple)
    #expect(ripple.glow(at: 30 - front) == 1 && ripple.glow(at: 30 + front) == 1)
    #expect((0..<4).allSatisfy { g[$0, 30 + front] && g[$0, 30 - front] })
    #expect(ripple.glow(at: 30 + front + 1) == 0)
    #expect(ripple.glow(at: 30 + front - 2) > 0 && ripple.glow(at: 30 + front - 2) < 1)
    #expect(ripple.glow(at: 30) == 0)
    for _ in 0..<30 { g.step(progress: 0, using: &rng) }
    #expect(g.ripple == nil)
}

@Test(arguments: [Automaton.Rule.life, .brain])
func automatonNeverStaysDeadOrFrozen(rule: Automaton.Rule) {
    var rng = SplitMix64(seed: 5)
    var field = Automaton(rule: rule, rows: 4, columns: 3, using: &rng)
    var frozenRun = 0
    var last = field.cells
    for _ in 0..<500 {
        field.step(using: &rng)
        #expect(field.cells.contains(.on))
        frozenRun = field.cells == last ? frozenRun + 1 : 0
        #expect(frozenRun <= Automaton.patience)
        last = field.cells
    }
}

@Test func lifeBlinkerOscillates() {
    var rng = SplitMix64(seed: 1)
    let o = Automaton.Cell.off, x = Automaton.Cell.on
    let row = [o, o, o, o, o]
    var field = Automaton(rule: .life, rows: 5, columns: 5, cells: row + row + [o, x, x, x, o] + row + row)
    field.step(using: &rng)
    #expect((0..<5).map { field[$0, 2] } == [o, x, x, x, o])
    #expect((0..<5).map { field[2, $0] } == [o, o, x, o, o])
}

@Test func brainCellsFireThenRestThenWakeOnTwoNeighbours() {
    var rng = SplitMix64(seed: 1)
    let o = Automaton.Cell.off, x = Automaton.Cell.on
    let row = [o, o, o, o, o, o]
    var field = Automaton(rule: .brain, rows: 6, columns: 6, cells: row + row + [o, o, x, x, o, o] + row + row + row)
    field.step(using: &rng)
    #expect(field[2, 2] == .dying && field[2, 3] == .dying)
    #expect(field[1, 2] == .on && field[1, 3] == .on && field[3, 2] == .on && field[3, 3] == .on)
    #expect(field[2, 1] == .off && field[2, 4] == .off)
    field.step(using: &rng)
    #expect(field[2, 2] == .off && field[1, 2] == .dying)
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

private func agent(_ id: String, _ state: AgentSession.State) -> AgentSession {
    AgentSession(id: id, source: "claude", title: id, project: nil, state: state, startedAt: nil, lastActivityAt: nil, revealURL: nil)
}

@Test func feedDecodesRaphaelJSONAndIgnoresUnknownFields() throws {
    let json = #"{"schemaVersion":1,"publishedAt":"2026-12-09T18:57:09Z","publisherPID":34934,"extra":true,"sessions":[{"source":"claude","id":"claude|log:/a.jsonl","title":"Fix notch","state":"working","lastActivityAt":"2026-12-09T18:57:08Z"}]}"#
    let feed = try AgentFeed.decode(Data(json.utf8))
    #expect(feed.publisherPID == 34934)
    #expect(feed.sessions == [AgentSession(id: "claude|log:/a.jsonl", source: "claude", title: "Fix notch", project: nil, state: .working, startedAt: nil, lastActivityAt: Date(timeIntervalSince1970: 1796842628), revealURL: nil)])
}

@Test func endedSessionsLingerAsDoneThenDisappear() {
    let t0 = Date(timeIntervalSince1970: 0)
    var roster = AgentRoster.merge([], with: [agent("a", .working), agent("b", .waiting)], at: t0)
    roster = AgentRoster.merge(roster, with: [agent("b", .working)], at: t0.addingTimeInterval(1))
    #expect(roster.map(\.status) == [.live(.working), .done(at: t0.addingTimeInterval(1))])
    roster = AgentRoster.merge(roster, with: [agent("b", .working)], at: t0.addingTimeInterval(3))
    #expect(roster.count == 2)
    #expect(AgentRoster.pruned(roster, at: t0.addingTimeInterval(5.1)).map(\.id) == ["b"])
}

@Test func collapsedPageAlternatesButJustFinishedAgentsWin() {
    let a = Date(timeIntervalSinceReferenceDate: 0), b = Date(timeIntervalSinceReferenceDate: NotchPage.rotation)
    let working = AgentRoster.merge([], with: [agent("a", .working)], at: a)
    let justFinished = AgentRoster.merge(working, with: [agent("a", .waiting)], at: a)
    let longIdle = AgentRoster.merge([], with: [agent("a", .waiting)], at: a)
    #expect(NotchPage.collapsed(hasMusic: true, agents: [], at: a) == .primary)
    #expect(NotchPage.collapsed(hasMusic: false, agents: working, at: a) == .agents)
    #expect([a, b].map { NotchPage.collapsed(hasMusic: true, agents: working, at: $0) } == [.primary, .agents])
    #expect([a, b].map { NotchPage.collapsed(hasMusic: true, agents: justFinished, at: $0) } == [.agents, .agents])
    #expect([a, b].map { NotchPage.collapsed(hasMusic: true, agents: longIdle, at: $0) } == [.primary, .agents])
    #expect(!justFinished[0].needsAttention(at: a.addingTimeInterval(TrackedAgent.attentionWindow)))
}

@Test func sharePromptMatchesRaphaelsFormat() {
    let prompt = AgentShare.prompt(sessionID: "aaaa1111parser")
    #expect(prompt == "Continue from another agent's session recorded in Raphael. Call the raphael MCP tool session_context with id \"s:aaaa1111pars\" (if the tool is unavailable, run `raphael context s:aaaa1111pars`). Summarise where that session stands, then wait for my instructions.")
}

@Test func feedCarriesTheIndexedSessionIDAndFolder() throws {
    let json = #"{"schemaVersion":1,"publishedAt":"2026-12-09T18:57:09Z","publisherPID":1,"sessions":[{"source":"codex","id":"codex|log:/b.jsonl","sessionID":"7be68e2794302492","cwd":"/work/it's","title":"t","state":"waiting"}]}"#
    let session = try #require(try AgentFeed.decode(Data(json.utf8)).sessions.first)
    #expect(session.sessionID.map(AgentShare.reference) == "s:7be68e279430")
    #expect(AgentShare.launchScript(executable: "/opt/homebrew/bin/codex", cwd: session.cwd)
        == "#!/bin/zsh -l\nrm -f -- \"$0\"\ncd '/work/it'\\''s' || exit 1\nexec '/opt/homebrew/bin/codex'\n")
}

@Test func shareTargetsResolveOnlyInstalledExecutables() {
    let present: Set = ["/h/.local/bin/claude", "/opt/homebrew/bin/codex"]
    #expect(AgentShare.Target.claude.executable(home: "/h", fileExists: present.contains) == "/h/.local/bin/claude")
    #expect(AgentShare.Target.codex.executable(home: "/h", fileExists: present.contains) == "/opt/homebrew/bin/codex")
    #expect(AgentShare.Target.codex.executable(home: "/h", fileExists: { _ in false }) == nil)
}

@Test func collapsedHeadlineCountsTheGroupItNames() {
    let t = Date(timeIntervalSinceReferenceDate: 0)
    let working = AgentRoster.merge([], with: [agent("a", .working), agent("b", .working)], at: t)
    let oneFinished = AgentRoster.merge(working, with: [agent("a", .waiting), agent("b", .working), agent("c", .waiting)], at: t)
    let allFinished = AgentRoster.merge(working, with: [agent("a", .waiting), agent("b", .waiting)], at: t)
    let idle = AgentRoster.merge([], with: [agent("a", .waiting), agent("b", .waiting), agent("c", .stuck)], at: t)
    let ended = AgentRoster.merge(working, with: [], at: t)
    #expect(AgentHeadline(working, at: t) == .working(2))
    #expect(AgentHeadline(oneFinished, at: t) == .needsYou(1))
    #expect(AgentHeadline(allFinished, at: t) == .needsYou(2))
    #expect(AgentHeadline(idle, at: t) == .idle(3))
    #expect(AgentHeadline(ended, at: t) == .done(2))
}

@Test(arguments: [("claude", AgentKind.claude), ("codex", .codex), ("Cursor", .cursor), ("opencode", .other("opencode"))])
func agentKindFollowsTheFeedSource(source: String, kind: AgentKind) {
    #expect(AgentKind(source: source) == kind)
}

@Test func raphaelHitsDecodeWithAndWithoutOptionalFields() throws {
    let json = """
    [{"kind":"conversation","id":"0123abcd","title":"Mac notch music display","snippet":"user: can we make…",
      "agent":"claude","project":"starling","date":"2026-12-10T08:30:00Z","open":"raphael://session/0123abcd"},
     {"kind":"memory","id":"/notes/a.md:4","title":"Evidence","snippet":"Use source citations",
      "open":"raphael://source?path=%2Fnotes%2Fa.md&line=4"}]
    """
    let hits = try RaphaelSearch.decode(Data(json.utf8))
    #expect(hits.count == 2)
    #expect(hits[0].kind == .conversation && hits[0].agent == "claude" && hits[0].date != nil)
    #expect(hits[0].open.absoluteString == "raphael://session/0123abcd")
    #expect(hits[1].kind == .memory && hits[1].agent == nil && hits[1].date == nil)
}

@Test func raphaelCLIIsFoundInLocalBinBeforePath() {
    let home = URL(fileURLWithPath: "/Users/x")
    let found = RaphaelSearch.executable(home: home, path: "/usr/bin:/opt/tools") { $0 == "/opt/tools/raphael" || $0 == "/Users/x/.local/bin/raphael" }
    #expect(found?.path == "/Users/x/.local/bin/raphael")
    #expect(RaphaelSearch.executable(home: home, path: "/opt/tools") { $0 == "/opt/tools/raphael" }?.path == "/opt/tools/raphael")
    #expect(RaphaelSearch.executable(home: home, path: nil) { _ in false } == nil)
}

@Test func searchSelectionStaysInsideTheResults() {
    #expect(RaphaelSearch.move(0, by: -1, count: 3) == 0)
    #expect(RaphaelSearch.move(2, by: 1, count: 3) == 2)
    #expect(RaphaelSearch.move(1, by: 1, count: 3) == 2)
    #expect(RaphaelSearch.move(4, by: 0, count: 0) == 0)
    #expect(RaphaelSearch.arguments(for: "notch") == ["search", "notch", "--json", "--limit", "6"])
}

@Test func searchPanelGrowsWithResultsUpToTheLimit() {
    let layout = NotchLayout(notchWidth: 190, notchHeight: 32, hasHardwareNotch: true)
    #expect(layout.searchSize(rows: 2).height - layout.searchSize(rows: 0).height == 2 * NotchLayout.searchRowHeight)
    #expect(layout.searchSize(rows: 40) == layout.searchSize(rows: RaphaelSearch.resultLimit))
}
