import SwiftUI

/// The field guide as a sheet of its own.
struct FieldGuideScreen: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            FieldGuideList()
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
    }
}

/// Every entry by category. Goes inside a NavigationStack.
struct FieldGuideList: View {
    /// The entry to scroll to and outline.
    let focus: String?

    @EnvironmentObject private var game: GameStore
    /// Unread entries that came into view. They count as read when the guide closes, so
    /// their dots stay while the player is looking.
    @State private var seen: Set<String> = []

    private let cards = [GridItem(.adaptive(minimum: 230), spacing: 10, alignment: .top)]
    private let blanks = [GridItem(.adaptive(minimum: 40), spacing: 6)]

    init(focus: String? = nil) { self.focus = focus }

    private var progress: String { "\(game.state.discoveredCount)/\(FieldGuide.all.count)" }

    var body: some View {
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
        .navigationTitle(Text("Field guide"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                HStack(spacing: 6) {
                    Image(systemName: "book.fill")
                    Text(verbatim: progress).monospacedDigit()
                }
                .font(.headline)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Field guide"))
                .accessibilityValue(Text("\(game.state.discoveredCount) of \(FieldGuide.all.count)"))
            }
        }
        .onDisappear { game.markGuideRead(Array(seen)) }
    }

    private func section(_ category: FieldGuide.Category) -> some View {
        let entries = FieldGuide.entries(in: category)
        let known = entries.filter { game.state.hasDiscovered($0.id) }
        let unknown = entries.count - known.count
        return VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: category.title)
                .font(.headline)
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
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(verbatim: entry.title).font(.subheadline.weight(.bold))
                Spacer(minLength: 0)
                if isUnread { UnreadDot() }
            }
            Text(verbatim: entry.fact)
                .font(.footnote)
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.leading)
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
        .hiveSpotlight(entry.id == focus)
        .accessibilityElement(children: .combine)
        .onChange(of: isUnread, initial: true) { _, unread in
            if unread { seen.insert(entry.id) }
        }
    }

    private var blank: some View {
        Text(verbatim: "?")
            .font(.subheadline.weight(.bold))
            .foregroundStyle(.secondary)
            .frame(width: 40, height: 36)
            .background(Color.primary.opacity(0.08), in: HexShape())
    }
}
