import XCTest
@testable import NectarCore

/// The big rocks and the ruins: where they lie, what they cost, and how older hives get them.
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

    func testAGrownHiveStillGetsEveryRockAndRuin() {
        var s = GameState(now: start)
        s.obstacles = Balance.startingObstacles
        for kind in [StructureKind.broodNursery, .ripeningGallery, .guardPost, .pollenPantry, .nectarCells, .honeyStores,
                     .guardPost, .pollenPantry, .nectarCells, .honeyStores, .guardPost] {
            guard let spot = s.suggestedSpot(for: kind) else { return XCTFail("no room for \(kind)") }
            s.placed?.append(Structure(kind: kind, level: 3, at: spot))
        }
        s.layRocks()
        XCTAssertEqual(rocks(s).count, Balance.rockCount)
        XCTAssertEqual((s.obstacles ?? []).filter { $0.ruin != nil }.count, Balance.ruinPlaces.count)
        assertTidy(s)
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
        old.placed?.append(Structure(kind: .honeyStores, level: 2, at: Hex(4, 3)))
        old.placed?.append(Structure(kind: .guardPost, level: 1, at: Hex(-7, 4)))
        // As it comes from the disk.
        var s = try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(old))
        XCTAssertNil(s.rocksLaid)
        s.advance(to: start.addingTimeInterval(60))
        XCTAssertEqual(rocks(s).count, Balance.rockCount)
        XCTAssertEqual(s.obstacles?.count, Balance.startingObstacleCount + Balance.rockCount + Balance.ruinPlaces.count)
        assertTidy(s)
        // Cleared rocks don't come back.
        s.obstacles?.removeAll(where: \.isRock)
        s.advance(to: start.addingTimeInterval(120))
        XCTAssertEqual(rocks(s).count, 0)
    }

    func testRepairingARuinBringsBackAnExtraChamber() throws {
        var s = GameState(now: start)
        let ruins = (s.obstacles ?? []).filter { $0.ruin != nil }
        XCTAssertEqual(Set(ruins.compactMap(\.ruin)), [.honeyStores, .guardPost])
        let old = try XCTUnwrap(ruins.first { $0.ruin == .honeyStores })
        // Ruins are not rubbish, and a rock is no ruin.
        s.honey = 100
        XCTAssertEqual(s.clear(old.id), .doesNotFit)
        XCTAssertEqual(s.repair(try XCTUnwrap(rocks(s).first).id, now: start), .doesNotFit)
        XCTAssertEqual(s.repair(old.id, now: start), .notEnoughHoney(short: 50))
        s.honey = 200
        let room = s.honeyCap
        XCTAssertNil(s.repair(old.id, now: start))
        XCTAssertEqual(s.honey, 50, accuracy: 0.001)
        XCTAssertEqual(s.freeBuilderTeams, 0)
        XCTAssertFalse((s.obstacles ?? []).contains { $0.id == old.id })
        XCTAssertEqual(s.structures.last?.at, old.at)
        XCTAssertEqual(s.honeyCap, room)
        assertTidy(s)
        let events = s.advance(to: start.addingTimeInterval(2 * 3600))
        XCTAssertTrue(events.contains(.buildFinished(.honeyStores, level: 1)))
        XCTAssertEqual(s.honeyCap, room * 2)
        // It doesn't use up what the Queen's Chamber allows, and can be upgraded like any other.
        XCTAssertEqual(s.count(.honeyStores), 2)
        XCTAssertEqual(s.countTowardLimit(.honeyStores), 1)
    }

    func testARepairedGuardPostLeavesRoomForANewOne() throws {
        var s = GameState(now: start)
        s.honey = 400
        let old = try XCTUnwrap((s.obstacles ?? []).first { $0.ruin == .guardPost })
        XCTAssertNil(s.repair(old.id, now: start))
        s.advance(to: start.addingTimeInterval(2 * 3600))
        XCTAssertEqual(s.guardStrength, 1)
        XCTAssertNil(s.placeBlock(.guardPost))
    }
}
