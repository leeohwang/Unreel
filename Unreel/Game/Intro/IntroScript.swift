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
                IntroLine(.huneeCalm, "Oh good, you're here! I'm Hunee. I've flown for this hive since before my knees creaked. All six of them."),
                IntroLine(.huneeCalm, "It's small, but it's ours. And now it's yours too."),
            ]
        case .taunt:
            return [
                IntroLine(.buzzkillTaunt, "Sniff, sniff. Is that honey? Name's Buzzkill. I'll be taking all of it."),
            ]
        case .attack:
            return [
                IntroLine(.buzzkillTaunt, "You built a little guard hut? Adorable. I brought two cousins.", button: "Let them come"),
            ]
        case .relief:
            return [
                IntroLine(.buzzkillBeaten, "Ow. Fine. Your honey smells weird anyway."),
                IntroLine(.huneeCalm, "Not a drop taken! And wax mends itself, so a hive never stays broken."),
                IntroLine(.huneeCalm, "Now for the real secret. This hive runs on what you do in your own day."),
            ]
        // Shown once the chamber stands.
        case .gallery:
            return [IntroLine(.huneeCalm, "This is where nectar ripens into honey. Honey builds everything else.")]
        case .nursery:
            return [IntroLine(.huneeCalm, "Every hour Instagram stays locked becomes pollen, and pollen raises new bees.")]
        case .upgradeQueen:
            return [IntroLine(.huneeCalm, "Long live the Queen! Her level unlocks everything else.")]
        case .handover:
            return [
                IntroLine(.huneeCalm, "That's all I know, and I know a lot. Do one real thing, tick it in Today, and watch us fly."),
            ]
        default:
            return []
        }
    }

    // MARK: Short lines while the player does something

    static let tapBuild = IntroLine(.huneeAlarmed, "Wasps! We need a Guard Post. Tap Build, quick!")
    static let pickGuardPost = IntroLine(.huneeAlarmed, "Pick the Guard Post, the one with the bright outline.")
    static let placeGuardPost = IntroLine(.huneeAlarmed, "Drag it anywhere you like, then tap the green tick.")
    static let finishGuardPost = IntroLine(.huneeAlarmed, "No time to wait! Tap Finish now. This one is free.")
    static let openGuardPost = IntroLine(.huneeAlarmed, "Tap the Guard Post so we can hurry it up.")
    static let doesNotFit = IntroLine(.huneeCalm, "Too cramped there. Drag it to some open comb.")

    static let foragersOut = IntroLine(.huneeCalm, "There they go! They'll be back with nectar in a moment.")
    static let foragersHome = IntroLine(.huneeCalm, "Fresh nectar, straight from your good deed.")
    static let buildGallery = IntroLine(.huneeCalm, "All that nectar needs a Ripening Gallery. Tap Build.")
    static let buildNursery = IntroLine(.huneeCalm, "Now a Brood Nursery, for the babies.")
    static let upgradeQueen = IntroLine(.huneeCalm, "The Queen would like a bigger room. Tap her chamber.")
    static let tapUpgrade = IntroLine(.huneeCalm, "Tap Upgrade. Bow a little if you like.")

    // MARK: Cards

    static let taskLine = IntroLine(.huneeCalm, "What is one real thing you'll do today? Small counts.")
    static let taskPrefix = "i.e."
    /// These roll by in the empty field.
    static let taskIdeas = ["clean up room", "workout", "call mom", "read 10 pages", "drink water", "study for 30 min"]
    static let taskButton = "Add it"

    static let tickLine = IntroLine(.huneeCalm, "Tick it! This first one is on the house.")
    static let tickNote = "From the next task on, wait 15 minutes before you tick it, and foragers take 20 to 60 minutes. Honest work takes time."

    static let nameLine = IntroLine(.huneeCalm, "A hive this brave needs a name.")
    static let nameSuggestion = "Sunny Hollow"
    static let nameButton = "That's the one"

    static let sleepLine = IntroLine(.huneeCalm, "When do you sleep? A rested hive works faster, and a poor night never costs you anything.")
    static let healthReason = "Lets the hive see how you slept, so good nights speed it up."
    static let alertsReason = "Hear when builders and foragers are done. At most three a day, never after bedtime."
    static let alertsButton = "Allow notifications"
    static let sleepButton = "Continue"

    // MARK: For VoiceOver

    static let continueLabel = "Continue"
    static let tapToContinue = "tap to continue"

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
