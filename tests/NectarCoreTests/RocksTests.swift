import XCTest
@testable import NectarCore

/// The big rocks: where they lie, what they cost, and how older hives get them.
final class RocksTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_798_000_000)

    private func rocks(_ s: GameState) -> [Obstacle] { (s.obstacles ?? []).filter(\.isRock) }

    /// Every cell is on the comb and nothing overlaps.
    private func assertTidy(_ s: GameState, line: UInt = #line) {
        let cells = s.structures.flatMap(\.cells) + (s.obstacles ?? []).flatMap(\.cells)
        XCTAssertEqual(Set(cells).count, cells.count, line: line)
        XCTAssertTrue(cells.allSatisfy(GameState.isBuildable), line: line)
    }

    func testNewHiveHasRocksOutOfTheWayOfItsFirstChambers() {
        var s = GameState(now: start)
        XCTAssertEqual(rocks(s).count, Balance.rockCount)
        XCTAssertEqual(rocks(s).filter { $0.look == 4 }.count, 2)
        assertTidy(s)
        // The first chambers still go where they went before there were rocks.
        var bare = s
        bare.obstacles = Balance.startingObstacles
        for kind in [StructureKind.broodNursery, .ripeningGallery, .guardPost, .pollenPantry] {
            let spot = s.suggestedSpot(for: kind)
            XCTAssertNotNil(spot)
            XCTAssertEqual(spot, bare.suggestedSpot(for: kind), "\(kind)")
            guard let spot else { continue }
            s.placed?.append(Structure(kind: kind, level: 1, at: spot))
            bare.placed?.append(Structure(kind: kind, level: 1, at: spot))
        }
        assertTidy(s)
    }

    func testARockHoldsAllItsCellsUntilItIsCleared() throws {
        var s = GameState(now: start)
        s.honey = 100
        let boulder = try XCTUnwrap(rocks(s).first { $0.look == 4 })
        XCTAssertEqual(boulder.cells.count, 4)
        for cell in boulder.cells { XCTAssertFalse(s.fits(.decoration, at: cell)) }
        XCTAssertNil(s.clear(boulder.id))
        XCTAssertEqual(s.honey, 20, accuracy: 0.001)
        XCTAssertEqual(s.freeBuilderTeams, 0)
        // Still there halfway, gone at the end.
        XCTAssertEqual(s.advance(to: start.addingTimeInterval(5 * 60)), [])
        XCTAssertTrue(rocks(s).contains { $0.id == boulder.id })
        let events = s.advance(to: start.addingTimeInterval(3600))
        XCTAssertTrue(events.contains(.cleared(pollen: 30)))
        XCTAssertFalse(rocks(s).contains { $0.id == boulder.id })
        for cell in boulder.cells { XCTAssertTrue(s.fits(.decoration, at: cell)) }
    }

    func testARockTooDearSaysHowMuchIsMissing() throws {
        var s = GameState(now: start)
        s.honey = 30
        let rock = try XCTUnwrap(rocks(s).first { $0.look == 3 })
        XCTAssertEqual(s.clear(rock.id), .notEnoughHoney(short: 10))
        XCTAssertEqual(s.honey, 30)
    }

    func testAnOlderHiveGetsRocksOnceAndOnlyOnFreeGround() throws {
        var old = GameState(now: start)
        old.obstacles = Balance.startingObstacles
        old.rocksLaid = nil
        // It has built where two of the rocks would lie.
        old.placed?.append(Structure(kind: .honeyStores, level: 2, at: Hex(5, 3)))
        old.placed?.append(Structure(kind: .guardPost, level: 1, at: Hex(-7, 4)))
        // As it comes from the disk.
        var s = try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(old))
        XCTAssertNil(s.rocksLaid)
        s.advance(to: start.addingTimeInterval(60))
        XCTAssertEqual(rocks(s).count, Balance.rockCount)
        XCTAssertEqual(s.obstacles?.count, Balance.startingObstacleCount + Balance.rockCount)
        assertTidy(s)
        // Cleared rocks don't come back.
        s.obstacles?.removeAll(where: \.isRock)
        s.advance(to: start.addingTimeInterval(120))
        XCTAssertEqual(rocks(s).count, 0)
    }
}
