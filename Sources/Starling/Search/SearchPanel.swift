import StarlingCore
import SwiftUI

struct SearchPanel: View {
    @Bindable var search: RaphaelSearchModel
    let close: () -> Void

    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 8) {
            field
            content
            Spacer(minLength: 0)
        }
        .onAppear { focused = true }
    }

    private var field: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").font(.text(13)).foregroundStyle(Palette.muted)
            TextField("Search your agent sessions and notes", text: $search.query)
                .textFieldStyle(.plain)
                .font(.text(14))
                .foregroundStyle(Palette.primary)
                .focused($focused)
                .onKeyPress(.downArrow) { search.move(1); return .handled }
                .onKeyPress(.upArrow) { search.move(-1); return .handled }
                .onKeyPress(.return) { if search.openSelection() { close() }; return .handled }
                .onKeyPress(.escape) { close(); return .handled }
            if search.state == .searching { ProgressView().controlSize(.small) }
        }
        .padding(.horizontal, 12)
        .frame(height: 40)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    @ViewBuilder
    private var content: some View {
        switch search.state {
        case .empty, .searching:
            EmptyView()
        case .results(let hits):
            VStack(spacing: 0) {
                ForEach(Array(hits.enumerated()), id: \.element.id) { index, hit in
                    row(hit, selected: index == search.selection)
                        .onHover { if $0 { search.selection = index } }
                        .onTapGesture {
                            search.selection = index
                            if search.openSelection() { close() }
                        }
                }
            }
        case .noMatches:
            message("Nothing in Raphael matches that.")
        case .missingCLI:
            message("Install Raphael's command-line tool to search here: run raphael install from the Raphael app's folder.")
        case .failed(let reason):
            message(reason)
        }
    }

    private func row(_ hit: RaphaelHit, selected: Bool) -> some View {
        HStack(spacing: 10) {
            marker(hit).frame(width: 16)
            VStack(alignment: .leading, spacing: 2) {
                Text(hit.title).font(.text(13, .medium)).foregroundStyle(Palette.primary).lineLimit(1)
                Text(detail(hit)).font(.figures(11)).foregroundStyle(Palette.muted).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .frame(height: NotchLayout.searchRowHeight)
        .background(selected ? Palette.card : .clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func marker(_ hit: RaphaelHit) -> some View {
        switch hit.kind {
        case .conversation:
            Circle().fill(AgentKind(source: hit.agent ?? "").color).frame(width: 6, height: 6)
        case .memory:
            Image(systemName: "doc").font(.text(12)).foregroundStyle(Palette.muted)
        case .instruction:
            Image(systemName: "text.book.closed").font(.text(12)).foregroundStyle(Palette.muted)
        }
    }

    private func detail(_ hit: RaphaelHit) -> String {
        let date = hit.date?.formatted(.dateTime.day().month(.abbreviated))
        let parts: [String?] = switch hit.kind {
        case .conversation: [hit.agent, hit.project.map { URL(fileURLWithPath: $0).lastPathComponent }, date]
        case .memory, .instruction: [hit.id.split(separator: "/").suffix(2).joined(separator: "/")]
        }
        return parts.compactMap { $0 }.joined(separator: " · ")
    }

    private func message(_ text: String) -> some View {
        Text(text).font(.text(12)).foregroundStyle(Palette.secondary)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.top, 4)
    }
}
