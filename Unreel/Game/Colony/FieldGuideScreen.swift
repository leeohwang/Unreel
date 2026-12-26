import SwiftUI

/// Every entry by category. A sheet of its own, or pushed from the colony; the cross
/// closes the one and goes back from the other.
struct FieldGuideScreen: View {
    /// The entry to scroll to and outline.
    let focus: String?

    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss
    /// Unread entries that came into view. They count as read when the guide closes, so
    /// their dots stay while the player is looking.
    @State private var seen: Set<String> = []

    private let cards = [GridItem(.adaptive(minimum: 210), spacing: 10, alignment: .top)]
    private let blanks = [GridItem(.adaptive(minimum: 44), spacing: 6)]

    init(focus: String? = nil) { self.focus = focus }

    var body: some View {
        VStack(spacing: 0) {
            GameHeader(title: Text("Field guide")) { dismiss() }
                .overlay(alignment: .leading) { progress.padding(.leading, 12) }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        ForEach(FieldGuide.Category.allCases, id: \.self) { category in section(category) }
                    }
                    .padding(16)
                }
                .onAppear {
                    if let focus { proxy.scrollTo(focus, anchor: .center) }
                }
            }
        }
        .foregroundStyle(Art.ink)
        .background(GameUI.Palette.panel.ignoresSafeArea())
        .onDisappear { game.markGuideRead(Array(seen)) }
    }

    private var progress: some View {
        GameChip {
            Image(systemName: "book.fill").foregroundStyle(GameUI.Palette.honey)
            Text(verbatim: "\(game.state.discoveredCount)/\(FieldGuide.all.count)")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(game.state.discoveredCount) of \(FieldGuide.all.count) discovered"))
    }

    private func section(_ category: FieldGuide.Category) -> some View {
        let entries = FieldGuide.entries(in: category)
        let known = entries.filter { game.state.hasDiscovered($0.id) }
        let unknown = entries.count - known.count
        return VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: category.title)
                .font(GameUI.font(18))
                .accessibilityAddTraits(.isHeader)
            if !known.isEmpty {
                LazyVGrid(columns: cards, spacing: 10) {
                    ForEach(known) { entry in card(entry).id(entry.id) }
                }
            }
            if unknown > 0 {
                LazyVGrid(columns: blanks, spacing: 6) {
                    ForEach(0..<unknown, id: \.self) { _ in blank }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(unknown) not discovered"))
            }
        }
    }

    private func card(_ entry: FieldGuide.Entry) -> some View {
        let isUnread = game.state.unreadGuideIDs.contains(entry.id)
        return HStack(alignment: .top, spacing: 8) {
            if let look = portrait(entry) { BeePortrait(look: look, size: 84) }
            words(entry, isUnread: isUnread)
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .gamePanel(padding: 12)
        .hiveSpotlight(entry.id == focus, cornerRadius: 18)
        .accessibilityElement(children: .combine)
        .onChange(of: isUnread, initial: true) { _, unread in
            if unread { seen.insert(entry.id) }
        }
    }

    /// The character an entry about a job is about.
    private func portrait(_ entry: FieldGuide.Entry) -> BeeLook? {
        guard entry.category == .role else { return nil }
        return BeeLook.allCases.first { "role-" + $0.rawValue == entry.id }
    }

    private func words(_ entry: FieldGuide.Entry, isUnread: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 6) {
                Text(verbatim: entry.title).font(GameUI.font(16))
                Spacer(minLength: 0)
                if isUnread { UnreadDot().padding(.top, 4) }
            }
            Text(verbatim: entry.fact)
                .font(GameUI.font(13, weight: .semibold))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var blank: some View {
        Text(verbatim: "?")
            .font(GameUI.font(17))
            .opacity(0.6)
            .frame(width: 44, height: 39)
            .background {
                ZStack {
                    HexShape().fill(GameUI.Palette.tile)
                    HexShape().stroke(GameUI.Palette.edge.opacity(0.6), lineWidth: 2)
                }
            }
    }
}
