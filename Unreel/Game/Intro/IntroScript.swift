import Foundation

/// The steps of the guided intro, in order. The number is what gets saved, so keep the numbers.
enum IntroStep: Int, CaseIterable {
    case welcome = 1, taunt, alarm, guardPost, placeGuard, finishNow, attack, raid, relief
    case firstTask, tickTask, foragers, gallery, nursery, nameHive, upgradeQueen, sleep, handover

    var next: IntroStep? { IntroStep(rawValue: rawValue + 1) }
}

/// Who is talking, and in which pose.
enum IntroSpeaker: Equatable {
    case huneeCalm, huneeAlarmed, buzzkillTaunt, buzzkillBeaten

    var name: String {
        switch self {
        case .huneeCalm, .huneeAlarmed: return "Hunee"
        case .buzzkillTaunt, .buzzkillBeaten: return "Buzzkill"
        }
    }
    /// Buzzkill stands on the right, everyone else on the left.
    var isOnRight: Bool { self == .buzzkillTaunt || self == .buzzkillBeaten }
}

/// One bubble.
struct IntroLine: Equatable {
    let speaker: IntroSpeaker
    let text: String
    /// When set, the bubble has this button and tapping elsewhere doesn't go on.
    var button: String?

    init(_ speaker: IntroSpeaker, _ text: String, button: String? = nil) {
        self.speaker = speaker
        self.text = text
        self.button = button
    }
}

/// Every word of the intro. Change the wording here; nothing else depends on it.
enum IntroScript {
    // MARK: Bubbles to read (the hive is dimmed, a tap goes on)

    static func read(_ step: IntroStep) -> [IntroLine] {
        switch step {
        case .welcome:
            return [
                IntroLine(.huneeCalm, "I'm Hunee, the oldest forager here, creaky knees and all!"),
                IntroLine(.huneeCalm, "This little hive is ours, and now it's yours too."),
            ]
        case .taunt:
            return [
                IntroLine(.buzzkillTaunt, "I'm Buzzkill, and I'll be taking all that honey."),
            ]
        case .attack:
            return [
                IntroLine(.buzzkillTaunt, "Adorable guard hut, but I brought two cousins.", button: "Let them come"),
            ]
        case .relief:
            return [
                IntroLine(.buzzkillBeaten, "Ow, fine, your honey smells weird anyway."),
                IntroLine(.huneeCalm, "Not a drop taken, and broken wax always mends itself!"),
                IntroLine(.huneeCalm, "The real secret: this hive runs on what you do each day."),
            ]
        // Shown once the chamber stands.
        case .gallery:
            return [IntroLine(.huneeCalm, "Here nectar ripens into honey, and honey builds everything else.")]
        case .nursery:
            return [IntroLine(.huneeCalm, "Every hour Instagram stays locked makes pollen, which raises new bees.")]
        case .upgradeQueen:
            return [IntroLine(.huneeCalm, "Long live the Queen: her level unlocks everything else!")]
        case .handover:
            return [
                IntroLine(.huneeCalm, "Do one real thing, tick it in Today, and watch us fly!"),
            ]
        default:
            return []
        }
    }

    // MARK: Short lines while the player does something

    static let tapBuild = IntroLine(.huneeAlarmed, "Wasps! Tap Build for a Guard Post, quick!")
    static let pickGuardPost = IntroLine(.huneeAlarmed, "Pick the Guard Post with the bright outline.")
    static let placeGuardPost = IntroLine(.huneeAlarmed, "Drag it anywhere, then tap the green tick.")
    static let finishGuardPost = IntroLine(.huneeAlarmed, "No time to wait, tap Finish now for free!")
    static let openGuardPost = IntroLine(.huneeAlarmed, "Tap the Guard Post to hurry it up.")
    static let doesNotFit = IntroLine(.huneeCalm, "Too cramped, drag it to some open comb.")

    static let foragersOut = IntroLine(.huneeCalm, "There they go, back with nectar in a moment!")
    static let foragersHome = IntroLine(.huneeCalm, "Fresh nectar, straight from your good deed.")
    static let buildGallery = IntroLine(.huneeCalm, "Tap Build: all that nectar needs a Ripening Gallery.")
    static let buildNursery = IntroLine(.huneeCalm, "Now a Brood Nursery, for the babies.")
    static let upgradeQueen = IntroLine(.huneeCalm, "Tap the Queen's chamber, she wants a bigger room.")
    static let tapUpgrade = IntroLine(.huneeCalm, "Tap Upgrade, and bow a little if you like.")

    // MARK: Cards

    static let taskLine = IntroLine(.huneeCalm, "What's one real thing you'll do today?")
    static let taskPrefix = "i.e."
    /// These roll by in the empty field.
    static let taskIdeas = ["clean up room", "workout", "call mom", "read 10 pages", "drink water", "study for 30 min"]
    static let taskButton = "Add it"

    static let tickLine = IntroLine(.huneeCalm, "Tick it now, but later tasks need 15 minutes first.")

    static let nameLine = IntroLine(.huneeCalm, "A hive this brave needs a name.")
    static let nameSuggestion = "Sunny Hollow"
    static let nameButton = "That's the one"

    static let sleepLine = IntroLine(.huneeCalm, "When do you sleep? Good nights make the hive faster.")
    static let alertsButton = "Allow notifications"
    static let sleepButton = "Continue"

    // MARK: For VoiceOver

    static let continueLabel = "Continue"

    static func instruction(_ pointer: IntroPointer) -> String {
        switch pointer {
        case .buildButton: return "Tap Build."
        case .buildRow(let kind): return "Tap \(kind.name)."
        case .confirm: return "Tap Put it here."
        case .structure(_, let kind): return "Tap \(kind.name)."
        case .finishNow: return "Tap Finish now."
        case .upgrade: return "Tap Upgrade."
        case .todayTab: return "Your tasks are in the Today tab."
        }
    }
}

/// What an arrow points at.
enum IntroPointer: Hashable {
    case buildButton, confirm, todayTab
    case buildRow(StructureKind)
    case structure(UUID, StructureKind)
    case finishNow(UUID), upgrade(UUID)
}
