import AppKit
import Observation
import StarlingCore

@MainActor
@Observable
final class RaphaelSearchModel {
    enum State: Equatable {
        case empty, searching, results([RaphaelHit]), noMatches, missingCLI, failed(String)
    }

    var query = "" {
        didSet { if query != oldValue { schedule() } }
    }
    private(set) var state = State.empty
    var selection = 0

    @ObservationIgnored private var task: Task<Void, Never>?

    var rowCount: Int {
        switch state {
        case .empty, .searching: 0
        case .results(let hits): hits.count
        case .noMatches, .missingCLI, .failed: 1
        }
    }

    var hits: [RaphaelHit] {
        if case .results(let hits) = state { return hits }
        return []
    }

    func reset() {
        task?.cancel()
        query = ""
        state = .empty
        selection = 0
    }

    func move(_ step: Int) {
        selection = RaphaelSearch.move(selection, by: step, count: hits.count)
    }

    func openSelection() -> Bool {
        guard hits.indices.contains(selection) else { return false }
        NSWorkspace.shared.open(hits[selection].open)
        return true
    }

    private func schedule() {
        task?.cancel()
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { state = .empty; return }
        guard let cli = RaphaelSearch.executable(home: FileManager.default.homeDirectoryForCurrentUser,
                                                 path: ProcessInfo.processInfo.environment["PATH"],
                                                 isExecutable: FileManager.default.isExecutableFile(atPath:)) else {
            state = .missingCLI
            return
        }
        if hits.isEmpty { state = .searching }
        task = Task {
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled else { return }
            let outcome = await Self.run(cli, arguments: RaphaelSearch.arguments(for: query))
            guard !Task.isCancelled else { return }
            switch outcome {
            case .success(let hits):
                state = hits.isEmpty ? .noMatches : .results(hits)
                selection = 0
            case .failure(let error):
                state = .failed(error.localizedDescription)
            }
        }
    }

    private nonisolated static func run(_ cli: URL, arguments: [String]) async -> Result<[RaphaelHit], Error> {
        let process = Process()
        process.executableURL = cli
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        return await withTaskCancellationHandler {
            await Task.detached {
                do {
                    try process.run()
                    let data = output.fileHandleForReading.readDataToEndOfFile()
                    process.waitUntilExit()
                    guard process.terminationStatus == 0 else { throw SearchError.exit(process.terminationStatus) }
                    return .success(try RaphaelSearch.decode(data))
                } catch {
                    return .failure(error)
                }
            }.value
        } onCancel: {
            if process.isRunning { process.terminate() }
        }
    }

    private enum SearchError: LocalizedError {
        case exit(Int32)
        var errorDescription: String? {
            switch self { case .exit(let code): "Raphael search stopped with code \(code)." }
        }
    }
}
