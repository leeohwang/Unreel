import Foundation

/// The daily basket. The first three things the player does in a day (tasks done, and the
/// evening journal) fill it; a full basket waits to be opened with one tap. What is in it is
/// known from the start of the day, and every seventh day of the streak adds royal jelly.
///
/// A full basket nobody opened is not lost: it is emptied into the stores when the next
/// game day begins.
///
/// Saved under one optional field of `GameState`, so older hives still load.
struct DailyBasket: Codable, Equatable {
    /// The game day it belongs to.
    var day: String
    var opened = false
}

/// What a basket holds.
struct BasketReward: Equatable {
    var honey: Double
    var pollen: Double
    var royalJelly: Int
}

extension Balance {
    /// Things to do in a day before the basket is full.
    static let basketSize = 3
    /// By Queen's Chamber level: about a quarter of a day's nectar.
    static func basketHoney(chamberLevel: Int) -> Double { [30, 45, 60, 80, 100][min(max(chamberLevel, 1), 5) - 1] }
    static func basketPollen(chamberLevel: Int) -> Double { 5 * Double(min(max(chamberLevel, 1), 5)) }
    /// Every so many days of the streak the basket holds royal jelly too.
    static let basketJellyEvery = 7
}

extension GameState {
    /// What the player did on a game day, as far as the basket counts.
    func basketDeeds(on day: String) -> Int {
        let done = tasks.filter { $0.day == day && $0.isDone }.count + (journalEntry(on: day) == nil ? 0 : 1)
        return min(done, Balance.basketSize)
    }

    /// How full today's basket is.
    var basketFill: Int { basket.map { basketDeeds(on: $0.day) } ?? 0 }
    var basketOpened: Bool { basket?.opened ?? false }
    /// Full, and not opened yet.
    var basketReady: Bool { basket != nil && !basketOpened && basketFill >= Balance.basketSize }

    /// The streak day the basket counts as: today's, whether or not today has had its action yet.
    private func basketStreakDay(_ day: String) -> Int {
        streak.lastActionDay == day ? streak.count : streak.count + 1
    }

    /// What is in the basket now.
    var basketReward: BasketReward {
        let level = level(.queensChamber)
        let isGolden = basket.map { basketStreakDay($0.day) % Balance.basketJellyEvery == 0 } ?? false
        return BasketReward(honey: Balance.basketHoney(chamberLevel: level), pollen: Balance.basketPollen(chamberLevel: level),
                            royalJelly: isGolden ? 1 : 0)
    }

    /// Days of the streak until a basket holds royal jelly: 0 when today's does.
    var basketDaysToJelly: Int {
        guard let basket else { return 0 }
        let rest = basketStreakDay(basket.day) % Balance.basketJellyEvery
        return rest == 0 ? 0 : Balance.basketJellyEvery - rest
    }

    /// The honey stores have room for what is in it. Without room it stays shut, so nothing is spilled.
    var basketFits: Bool { honeyCap - honey >= basketReward.honey }

    /// Opens a full basket. Nil when it is not full, already open, or there is no room for its honey.
    @discardableResult
    mutating func openBasket() -> BasketReward? {
        guard basketReady, basketFits else { return nil }
        return emptyBasket()
    }

    private mutating func emptyBasket() -> BasketReward {
        var reward = basketReward
        reward.honey = min(reward.honey, max(0, honeyCap - honey))
        reward.pollen = min(reward.pollen, max(0, pollenCap - pollen))
        honey += reward.honey
        pollen += reward.pollen
        royalJelly += reward.royalJelly
        basket?.opened = true
        return reward
    }

    /// Sets out a new basket each game day. Called at the end of `advance(to:)`.
    mutating func settleBasket(now: Date, calendar: Calendar = .current) {
        guard introDone else { return }
        let today = GameState.day(of: now, calendar: calendar)
        guard basket?.day != today else { return }
        if basketReady { _ = emptyBasket() }
        basket = DailyBasket(day: today)
    }

    #if DEBUG
    /// For testing on a phone: one more thing done today.
    mutating func debugFillBasket(now: Date, calendar: Calendar = .current) {
        let today = GameState.day(of: now, calendar: calendar)
        var task = TaskItem(title: "Test", day: today, createdAt: now)
        task.completedAt = now
        tasks.append(task)
        if basketOpened { basket?.opened = false }
    }
    #endif
}
