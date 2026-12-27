import Foundation

/// The daily basket.
extension GameStore {
    @discardableResult
    func openBasket() -> BasketReward? { act { s, _ in s.openBasket() } }

    #if DEBUG
    /// Debug builds only.
    func debugFillBasket() { act { $0.debugFillBasket(now: $1) } }
    func debugSightRaid() { act { $0.debugSightRaid(now: $1) } }
    #endif
}
