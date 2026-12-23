import SwiftUI
import UIKit

/// A cream panel for one part of the journal.
struct JournalCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content() }
            .frame(maxWidth: .infinity, alignment: .leading)
            .gamePanel()
            // The panel is cream in dark mode too, so what is on it stays dark.
            .environment(\.colorScheme, .light)
    }
}

/// A symbol, a short name and a value, as one line of a panel.
struct GameFactRow: View {
    let symbol: String
    let color: Color
    let title: Text
    let value: Text
    /// What VoiceOver says for the value, when that is a symbol.
    var spokenValue: Text?

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .heavy))
                .foregroundStyle(color)
                .frame(width: 30)
            title.font(GameUI.font(16))
            Spacer(minLength: 8)
            value.font(GameUI.font(16))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(spokenValue ?? value)
    }
}

/// A hammer and "2x": how fast builders work through the night after an on-time bedtime.
struct NightShiftBadge: View {
    var size: CGFloat = 16

    static var multiplier: String {
        Balance.nightShiftMultiplier.formatted(.number.precision(.fractionLength(0...2))) + "x"
    }

    var body: some View {
        HStack(spacing: size * 0.25) {
            Image(systemName: "hammer.fill").foregroundStyle(GameUI.Palette.header)
            Text(verbatim: NightShiftBadge.multiplier)
        }
        .font(GameUI.font(size))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Night shift: builders work at \(NightShiftBadge.multiplier) speed until morning"))
    }
}

extension View {
    /// A white box with a dark edge to type in.
    func journalField() -> some View {
        self
            .font(GameUI.font(16, weight: .semibold))
            .foregroundStyle(Art.ink)
            .padding(10)
            .background(Color.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(GameUI.Palette.edge, lineWidth: 2))
    }
}

/// Both answers of an entry. An answer left empty is skipped.
struct JournalAnswers: View {
    let entry: JournalEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !entry.wentWell.isEmpty {
                answer("hand.thumbsup.fill", GameUI.Palette.green, Text("What went well"), entry.wentWell)
            }
            if !entry.gotInTheWay.isEmpty {
                answer("exclamationmark.triangle.fill", GameUI.Palette.red, Text("What got in the way"), entry.gotInTheWay)
            }
        }
    }

    private func answer(_ symbol: String, _ color: Color, _ question: Text, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .heavy))
                .foregroundStyle(color)
                .frame(width: 26)
                .accessibilityLabel(question)
            Text(verbatim: text)
                .font(GameUI.font(16, weight: .semibold))
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A past day opened from the comb: its entry and its tasks.
struct JournalDayView: View {
    @EnvironmentObject var game: GameStore
    @Environment(\.dismiss) private var dismiss
    let day: String

    var body: some View {
        let record = game.state.dayRecord(on: day)
        let tasks = lines(record)
        VStack(spacing: 0) {
            GameHeader(title: Text(verbatim: JournalDates.title(day)), onClose: { dismiss() })
            ScrollView {
                HStack(alignment: .top, spacing: 14) {
                    // Two columns, so the task names have room for whole words.
                    VStack(spacing: 14) {
                        if let entry = game.state.journalEntry(on: day) {
                            JournalCard {
                                JournalAnswers(entry: entry)
                            }
                        }
                        if let record, record.vigor != nil || record.asleepSeconds != nil {
                            JournalCard {
                                if let vigor = record.vigor {
                                    GameFactRow(symbol: "bolt.fill", color: GameUI.Palette.honey,
                                                title: Text("Vigor"), value: Text(verbatim: vigor.name))
                                }
                                if let seconds = record.asleepSeconds {
                                    GameFactRow(symbol: "bed.double.fill", color: GameUI.Palette.blue,
                                                title: Text("Sleep"), value: Text(verbatim: GameTime.short(seconds)))
                                }
                            }
                        }
                    }
                    if !tasks.isEmpty {
                        JournalCard {
                            Text("Tasks").font(GameUI.font(18))
                            ForEach(tasks) { task in row(task) }
                        }
                    }
                }
                .padding(14)
            }
        }
        .background(GameBackdrop())
        .tint(TaskStyle.accent)
    }

    /// One task of the day, from the task itself or from the note kept after it is cleared.
    private struct Line: Identifiable {
        var id: String
        var title: String
        var done: Bool
        var nectar: Double
        var proof: ProofKind?
        var photo: String?
    }

    /// The game clears tasks after a month; the day's record keeps a short note of each.
    private func lines(_ record: DayRecord?) -> [Line] {
        let tasks = game.state.tasks(on: day)
        if tasks.isEmpty {
            return (record?.tasks ?? []).enumerated().map { index, note in
                Line(id: "note-\(index)", title: note.title, done: note.done, nectar: note.nectar, proof: note.proof)
            }
        }
        return tasks.map { task in
            let plan = game.state.proof(of: task)
            return Line(id: task.id.uuidString, title: task.title, done: task.isDone, nectar: task.nectarPaid,
                        proof: plan?.kind, photo: plan?.photo)
        }
    }

    private func row(_ task: Line) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: task.done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundStyle(task.done ? GameUI.Palette.green : GameUI.Palette.gray)
                    .accessibilityLabel(task.done ? Text("Done") : Text("Not done"))
                Text(verbatim: task.title).font(GameUI.font(16, weight: .bold))
                Spacer(minLength: 8)
                if task.done, task.nectar > 0 {
                    Amount(.nectar, task.nectar).fixedSize()
                }
            }
            .accessibilityElement(children: .combine)
            if task.proof == .focus {
                Image(systemName: "timer")
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(GameUI.Palette.header)
                    .accessibilityLabel(Text("Focus timer"))
            } else if task.proof == .photo {
                ProofThumbnail(file: task.photo)
            }
        }
    }
}

/// The photo handed in for a task, small; a tap shows it large. A camera stands in when it is gone.
private struct ProofThumbnail: View {
    let file: String?
    @State private var image: UIImage?
    @State private var showing = false

    var body: some View {
        Group {
            if let image {
                Button { showing = true } label: {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 48, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(GameUI.Palette.edge, lineWidth: 2))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Show photo"))
            } else {
                Image(systemName: "camera.fill")
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(GameUI.Palette.header)
                    .accessibilityLabel(Text("Photo"))
            }
        }
        .onAppear {
            if image == nil, let file { image = ProofPhotos.image(named: file) }
        }
        .fullScreenCover(isPresented: $showing) {
            if let image { ProofPhotoView(image: image) }
        }
    }
}

/// A proof photo, as large as fits.
private struct ProofPhotoView: View {
    @Environment(\.dismiss) private var dismiss
    let image: UIImage

    var body: some View {
        VStack(spacing: 0) {
            GameHeader(title: Text("Photo"), onClose: { dismiss() })
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(14)
        }
        .background(GameBackdrop())
    }
}
