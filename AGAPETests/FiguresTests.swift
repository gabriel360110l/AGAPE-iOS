import XCTest
@testable import AGAPE

/** The Journey's figures by fixed id (FiguresTest.kt): stable ids, the starters, never Christ or the Father, old saves. */
final class FiguresTests: XCTestCase {
    /** The names of the old Figure enum, before figures had ids. */
    private let oldEnumNames = ["TREE_OF_LIFE", "NOAH", "ABRAHAM", "JOSEPH", "MOSES", "DAVID", "SOLOMON", "ELIJAH", "ISAIAH", "PETER", "PAUL"]

    func testEveryIdIsUniqueAndStable() {
        let ids = Figures.all.map(\.id)
        XCTAssertEqual(ids.count, Set(ids).count)
        // book code, a dot, the English name: "gen.adam".
        let pattern = try! NSRegularExpression(pattern: "^[a-z0-9]{3}\\.[a-z][a-z_]*$")
        for id in ids {
            XCTAssertNotNil(pattern.firstMatch(in: id, range: NSRange(id.startIndex..., in: id)), "id '\(id)' must look like book.name")
        }
        for id in ["gen.adam", "gen.eve", "tob.tobias"] { XCTAssertNotNil(Figures.byId(id), "missing \(id)") }
    }

    func testTobiasStaysTheGuide() {
        XCTAssertEqual(Figures.tobias.role, .guide)
        XCTAssertEqual(Figures.tobias.id, "tob.tobias")
        XCTAssertFalse(FigureArt.portrait(Figures.tobias).isSketch)
    }

    func testANewPlayerStartsWithAdamAndEva() {
        XCTAssertEqual(Figures.playable(GameState()).map(\.id), ["gen.adam", "gen.eve"])
        XCTAssertTrue(Figures.starters.allSatisfy { $0.role == .playable })
        // They wait for their real pictures, so they are drawn as sketches for now.
        for f in Figures.starters { XCTAssertTrue(FigureArt.portrait(f).isSketch) }
    }

    func testChristAndTheFatherAreNeverPlayableOrPictured() {
        for id in Figures.neverPlayable {
            XCTAssertNil(Figures.byId(id), "\(id) must not be a figure")
            XCTAssertNil(Figures.resolve(id))
        }
        for f in Figures.all { XCTAssertFalse(Figures.isNeverPlayable(f.id), "\(f.id) names Christ or the Father") }
        XCTAssertTrue(Figures.isNeverPlayable("mat.jesus"))
        XCTAssertTrue(Figures.isNeverPlayable("CHRIST"))
        let s = GameState(figures: ["christ", "mat.jesus", "god_the_father", "gen.eve"])
        XCTAssertEqual(Figures.playable(s).map(\.id), ["gen.adam", "gen.eve"])
    }

    func testOldEnumNamesStillFindTheirFigure() {
        XCTAssertEqual(Set(Figures.legacyNames.keys), Set(oldEnumNames))
        for name in oldEnumNames {
            let f = Figures.resolve(name)
            XCTAssertNotNil(f, "old name \(name) is lost")
            XCTAssertEqual(f?.id.split(separator: ".").last.map(String.init), name.lowercased())
        }
        XCTAssertNil(Figures.resolve(""))
        XCTAssertNil(Figures.resolve(nil))
        XCTAssertNil(Figures.resolve("SOMEONE_ELSE"))
    }

    func testAnOldSaveWithoutFiguresStillReads() throws {
        // A document as the game saved it before figures had ids.
        let old = """
        {"stars":{"GEN.1":3,"GEN.2":2},"talents":145,"hearts":3,"heartsSince":1764763200000,\
        "playedDays":[20425,20426],"mistakes":[{"questionId":"GEN.2#q1","box":1,"due":20427}],\
        "levelsToday":1,"levelsTodayDay":20426,"badges":["MS.1.1"],"heartsBoughtToday":1,"heartsBoughtDay":20426}
        """
        let s = try JSONDecoder().decode(GameState.self, from: Data(old.utf8))
        XCTAssertEqual(s.stars, ["GEN.1": 3, "GEN.2": 2])
        XCTAssertEqual(s.talents, 145)
        XCTAssertEqual(s.hearts, 3)
        XCTAssertEqual(s.heartsBoughtToday, 1)
        XCTAssertEqual(s.badges, ["MS.1.1"])
        XCTAssertTrue(s.figures.isEmpty)
        XCTAssertEqual(Figures.playable(s).map(\.id), ["gen.adam", "gen.eve"])
        // Saving again adds nothing while no figure has been unlocked.
        let saved = String(decoding: try JSONEncoder().encode(s), as: UTF8.self)
        XCTAssertFalse(saved.contains("figures"))
    }

    func testSavedFiguresRoundTripAndOddEntriesAreDropped() throws {
        let s = GameState(figures: ["gen.eve", "gen.adam", "unknown", "NOAH"])
        let back = try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(back, s)
        XCTAssertEqual(Figures.playable(back).map(\.id), ["gen.adam", "gen.eve"])
    }

    func testEveryFigureHasItsOwnName() {
        let keys = Figures.all.map { figureNameKey($0.id) }
        XCTAssertEqual(Set(keys).count, Figures.all.count)
        XCTAssertEqual(figureNameKey(Figures.treeOfLife.id), "journey_fig_tree")
        XCTAssertEqual(figureNameKey("gen.eve"), "journey_fig_eve")
        XCTAssertFalse(keys.contains("journey_fig_pilgrim"))
    }

    func testZonesKeepTheirMedallionFigures() {
        XCTAssertEqual(Figures.ofZone(.eden, "GEN").map(\.id), ["gen.tree_of_life"])
        XCTAssertEqual(Figures.ofZone(.egypt, "GEN").map(\.id), ["gen.joseph"])
        XCTAssertEqual(Figures.ofZone(.egypt, "EXO").map(\.id), ["exo.moses"])
        for f in Figures.all where f.role == .portrait { XCTAssertFalse(FigureArt.portrait(f).isSketch) }
    }
}
