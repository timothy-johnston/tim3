import SwiftUI
import Tim3Core

struct SwitcherView: View {
    let model: AppModel
    @State private var query = ""
    @State private var highlighted: RowID?
    @FocusState private var focused: Bool

    private static let rowHeight: CGFloat = 28
    private static let listPadding: CGFloat = 6

    private var results: [SidebarRow] {
        SessionSearch.results(model.content.allRows, query: query)
    }

    var body: some View {
        let results = results
        let current = currentID(in: results)
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.textTertiary)
                TextField("Go to session", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15))
                    .foregroundStyle(Palette.textPrimary)
                    .focused($focused)
                    .onSubmit { choose(currentID(in: self.results)) }
                    .onKeyPress(.escape) {
                        model.closeSwitcher()
                        return .handled
                    }
                    .onKeyPress(.upArrow) {
                        move(by: -1)
                        return .handled
                    }
                    .onKeyPress(.downArrow) {
                        move(by: 1)
                        return .handled
                    }
                    .accessibilityIdentifier("switcher-field")
            }
            .padding(.horizontal, 14)
            .frame(height: 42)
            Divider()
            if results.isEmpty {
                Text("No matching sessions")
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(results) { row in
                                SwitcherRow(row: row, highlighted: row.id == current, now: model.now)
                                    .frame(height: Self.rowHeight)
                                    .id(row.id)
                                    .onTapGesture { choose(row.id) }
                            }
                        }
                        .padding(Self.listPadding)
                    }
                    .frame(height: min(CGFloat(results.count) * Self.rowHeight + Self.listPadding * 2, 360))
                    .onChange(of: highlighted) { _, id in
                        if let id { proxy.scrollTo(id) }
                    }
                }
            }
        }
        .frame(width: 560)
        .background(Palette.sidebar, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.divider))
        .shadow(color: .black.opacity(0.25), radius: 18, y: 8)
        .onChange(of: query) { highlighted = nil }
        .onChange(of: focused) { _, isFocused in
            if !isFocused { model.closeSwitcher() }
        }
        .onAppear {
            DispatchQueue.main.async { focused = true }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("switcher")
    }

    private func currentID(in results: [SidebarRow]) -> RowID? {
        if let highlighted, results.contains(where: { $0.id == highlighted }) { return highlighted }
        return results.first?.id
    }

    private func move(by offset: Int) {
        let results = results
        guard !results.isEmpty else { return }
        let index = results.firstIndex { $0.id == currentID(in: results) } ?? 0
        highlighted = results[min(max(index + offset, 0), results.count - 1)].id
    }

    private func choose(_ id: RowID?) {
        guard let id else { return }
        model.openFromSwitcher(id)
    }
}

struct SwitcherRow: View {
    let row: SidebarRow
    let highlighted: Bool
    let now: Date

    var body: some View {
        HStack(spacing: 0) {
            StatusDot(isRunning: row.isRunning, hasNewReply: row.hasNewReply)
                .frame(width: 20)
            Text(row.title)
                .font(.system(size: 13, weight: row.hasNewReply ? .semibold : .regular))
                .foregroundStyle(row.isArchived ? Palette.textTertiary : Palette.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 12)
            Text(ProjectPath.displayName(row.folder))
                .font(.system(size: 12))
                .foregroundStyle(Palette.textSecondary)
                .lineLimit(1)
            Text(RelativeTime.short(row.lastActivity, now: now))
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(Palette.textTertiary)
                .frame(width: 52, alignment: .trailing)
        }
        .padding(.horizontal, 6)
        .frame(maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: Metrics.cornerRadius)
                .fill(highlighted ? Palette.rowSelected : Color.clear)
        )
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.title)
        .accessibilityValue(row.statusText)
        .accessibilityAddTraits(highlighted ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("switcher-row")
    }
}
