import SwiftUI
import UIKit

/// A rounded card on the comb background.
struct JournalCard<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content() }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(TaskStyle.card(scheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// Both answers of an entry. An answer left empty is skipped.
struct JournalAnswers: View {
    let entry: JournalEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !entry.wentWell.isEmpty {
                answer(Text("What went well"), entry.wentWell)
            }
            if !entry.gotInTheWay.isEmpty {
                answer(Text("What got in the way"), entry.gotInTheWay)
            }
        }
    }

    private func answer(_ title: Text, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            title.font(.caption).foregroundStyle(.secondary)
            Text(text)
        }
    }
}

/// A past day opened from the comb: its entry, vigor, sleep and tasks.
struct JournalDayView: View {
    @EnvironmentObject var game: GameStore
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss
    let day: String

    /// One task of the day, from the task itself or from the note kept after it is cleared.
    private struct Line: Identifiable {
        var id: String
        var title: String
        var done: Bool
        var proof: ProofKind?
        var photo: String?
    }

    var body: some View {
        let record = game.state.dayRecord(on: day)
        let lines = self.lines(record)
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let entry = game.state.journalEntry(on: day) {
                        JournalCard {
                            JournalAnswers(entry: entry)
                            Text("Sealed at \(JournalDates.time(entry.sealedAt))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if let record, record.vigor != nil || record.asleepSeconds != nil {
                        JournalCard { vitals(record) }
                    }
                    JournalCard {
                        Text("Tasks that day").font(.headline)
                        if lines.isEmpty {
                            // The game clears tasks after a month; entries stay.
                            if record?.tasks == nil && GameState.days(from: day, to: game.today) > 31 {
                                Text("Tasks are kept for about a month, so this day's list is no longer here.")
                                    .foregroundStyle(.secondary)
                            } else {
                                Text("There were no tasks on this day.").foregroundStyle(.secondary)
                            }
                        }
                        ForEach(lines) { line in row(line) }
                    }
                }
                .padding()
            }
            .background(TaskStyle.background(scheme).ignoresSafeArea())
            .navigationTitle(Text(JournalDates.title(day)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(TaskStyle.accent)
    }

    private func lines(_ record: DayRecord?) -> [Line] {
        let tasks = game.state.tasks(on: day)
        if tasks.isEmpty {
            return (record?.tasks ?? []).enumerated().map { index, note in
                Line(id: "note-\(index)", title: note.title, done: note.done, proof: note.proof, photo: nil)
            }
        }
        return tasks.map { task in
            let plan = game.state.proof(of: task)
            return Line(id: task.id.uuidString, title: task.title, done: task.isDone, proof: plan?.kind, photo: plan?.photo)
        }
    }

    // MARK: Vigor and sleep

    private func vitals(_ record: DayRecord) -> some View {
        HStack(spacing: 24) {
            if let vigor = record.vigor {
                vital("bolt.fill", vigor.name)
                    .accessibilityLabel(Text("Vigor: \(vigor.name)"))
            }
            if let seconds = record.asleepSeconds {
                vital("bed.double.fill", hours(seconds))
                    .accessibilityLabel(Text("Sleep: \(hours(seconds))"))
            }
        }
    }

    private func vital(_ symbol: String, _ text: String) -> some View {
        Label {
            Text(text).monospacedDigit()
        } icon: {
            Image(systemName: symbol).foregroundStyle(TaskStyle.accent)
        }
        .font(.subheadline.weight(.semibold))
        .accessibilityElement(children: .ignore)
    }

    /// "7 h 30 min".
    private func hours(_ seconds: TimeInterval) -> String {
        let total = max(0, Int((seconds / 60).rounded()))
        return String(localized: "\(total / 60) h \(total % 60) min")
    }

    // MARK: Tasks

    private func row(_ line: Line) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: line.done ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(line.done ? TaskStyle.accent : Color.secondary)
                    .accessibilityLabel(line.done ? Text("Done") : Text("Not done"))
                Text(line.title)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 8)
            if let kind = line.proof {
                switch kind {
                case .focus:
                    Image(systemName: "timer")
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(Text("Focus timer"))
                case .photo:
                    ProofThumbnail(file: line.photo)
                }
            }
        }
    }
}

/// The photo handed in for a task, small; a tap shows it large. A camera stands in when there is none.
private struct ProofThumbnail: View {
    let file: String?
    @State private var image: UIImage?
    @State private var showing = false

    init(file: String?) { self.file = file }

    var body: some View {
        Group {
            if let image {
                Button { showing = true } label: {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Show photo"))
            } else {
                Image(systemName: "camera.fill")
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(Text("Photo"))
            }
        }
        .onAppear {
            if image == nil, let file { image = ProofPhotos.image(named: file) }
        }
        .sheet(isPresented: $showing) {
            if let image { ProofPhotoView(image: image) }
        }
    }
}

/// A proof photo, as large as fits.
private struct ProofPhotoView: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss
    let image: UIImage

    var body: some View {
        NavigationStack {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()
                .background(TaskStyle.background(scheme).ignoresSafeArea())
                .accessibilityLabel(Text("Photo"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
        .tint(TaskStyle.accent)
    }
}
