import XCTest
@testable import BattleBear

final class BattleBearTests: XCTestCase {
    func record(_ time: String = "2026-10-04 10:00:00", own: [Int] = [400,200,400], enemy: [Int] = [500,200,300]) -> BattleRecord {
        var r = BattleRecord(); r.timestamp = time; r.role = .attack; r.outcome = .defeat; r.opponent = "[KiL] Target"
        r.own = BattleSide(troops: 1000, losses: 0, injured: 200, lightlyInjured: 100, survivors: 700, counts: own)
        r.enemy = BattleSide(troops: 1000, losses: 0, injured: 300, lightlyInjured: 100, survivors: 600, counts: enemy)
        for key in BattleRecord.statKeys { r.own.stats[key] = 1500; r.enemy.stats[key] = 1600 }
        r.heroesSeen = true; r.expertsSeen = true
        return r
    }
    func testCandidateSpaceAndAndroidGoldenRanking() {
        XCTAssertEqual(BattleEngine.candidates.count,188)
        XCTAssertTrue(BattleEngine.candidates.allSatisfy(\.valid))
        XCTAssertEqual(Set(BattleEngine.candidates).count,188)
        // Expected values generated independently from the supplied Kotlin arithmetic.
        XCTAssertEqual(BattleEngine.rank(against: Formation(10,40,50)).map(\.text), ["20/60/20","25/55/20","20/55/25","30/50/20","25/50/25"])
    }
    func testUnknownAndIncompleteCannotRecommend() {
        XCTAssertNil(BattleEngine.recommend(for: BattleRecord(),history: []).formation)
        var r = record(); r.enemy.stats.removeValue(forKey: "Infantry Attack")
        XCTAssertFalse(r.validated)
        XCTAssertEqual(BattleEngine.recommend(for: r,history: []).source,"NONE")
    }
    func testForceGapAttackOnly() {
        var r = record(enemy: [2000,800,1200]); r.enemy.troops = 4000; r.enemy.survivors = 3600
        XCTAssertTrue(r.validated)
        XCTAssertEqual(BattleEngine.recommend(for: r,history: []).source,"FORCE GAP")
        r.role = .defense
        XCTAssertEqual(BattleEngine.recommend(for: r,history: []).source,"LAB")
    }
    func testEvidenceAndLossOnlyFallback() {
        let anchor = record()
        XCTAssertEqual(BattleEngine.recommend(for: anchor,history: [anchor]).source,"LAB")
        var win = record("2026-10-04 11:00:00",own: [200,300,500]); win.outcome = .victory
        XCTAssertEqual(BattleEngine.recommend(for: anchor,history: [anchor,win]).formation,Formation(20,30,50))
        XCTAssertEqual(BattleEngine.recommend(for: anchor,history: [anchor,win]).source,"EVIDENCE")
    }
    func testComparisonValidityAndNormalization() {
        let a = record()
        var b = record("2026-10-04 11:00:00",own: [200,300,500]); b.opponent = "kil target"
        XCTAssertTrue(BattleEngine.compare(a,b).valid)
        b.enemy.counts = [300,300,400]
        XCTAssertFalse(BattleEngine.compare(a,b).valid)
        XCTAssertFalse(BattleEngine.compare(a,a).valid)
    }
    func testAtomicPersistenceDeduplicatesAndKeepsValidatedRecord() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let storage = try SharedStore(directory: url)
        let r = record()
        try storage.save(r); try storage.save(r)
        var incomplete = r; incomplete.own.counts = nil
        try storage.save(incomplete)
        XCTAssertEqual(try storage.records().count,1)
        XCTAssertTrue(try XCTUnwrap(storage.records().first).validated)
    }
    func testScannerIgnoresLowerPageAndResetsOnNewTimestamp() throws {
        let scanner = ReportScanner()
        try scanner.consume(OCRFrame(tokens: [OCRToken(text:"Hero Comparison",x:0.5,y:0.5)],detectedRole:nil))
        XCTAssertNil(scanner.draft)
        func top(_ timestamp: String) -> OCRFrame {
            OCRFrame(tokens: [OCRToken(text:"Battle Overview",x:0.5,y:0.2),OCRToken(text:timestamp,x:0.5,y:0.1),OCRToken(text:"Victory",x:0.5,y:0.15)],detectedRole:.defense)
        }
        try scanner.consume(top("2026-10-04 10:00:00"))
        try scanner.consume(OCRFrame(tokens: [OCRToken(text:"Hero Comparison",x:0.5,y:0.5)],detectedRole:nil))
        XCTAssertTrue(scanner.draft?.heroesSeen == true)
        try scanner.consume(top("2026-10-04 11:00:00"))
        XCTAssertFalse(scanner.draft?.heroesSeen == true)
        XCTAssertEqual(scanner.draft?.role,.defense)
        try scanner.consume(OCRFrame(tokens: [],detectedRole:nil),now:Date().addingTimeInterval(10))
        XCTAssertNil(scanner.draft)
    }
    func testSpatialOverviewDoesNotSwapSides() throws {
        let scanner = ReportScanner()
        var tokens = [OCRToken(text:"Battle Overview",x:0.5,y:0.1),OCRToken(text:"2026-10-04 10:00:00",x:0.5,y:0.05),OCRToken(text:"Victory",x:0.5,y:0.15)]
        let labels = ["Troops","Losses","Injured","Lightly Injured","Survivors"]
        let ours = [1000,0,200,100,700], enemy = [2000,0,400,200,1400]
        for i in labels.indices {
            let y = 0.3+Double(i)*0.05
            tokens += [OCRToken(text:labels[i],x:0.5,y:y),OCRToken(text:String(ours[i]),x:0.2,y:y),OCRToken(text:String(enemy[i]),x:0.8,y:y)]
        }
        try scanner.consume(OCRFrame(tokens:tokens,detectedRole:.attack))
        XCTAssertEqual(scanner.draft?.own.troops,1000)
        XCTAssertEqual(scanner.draft?.enemy.troops,2000)
        XCTAssertEqual(scanner.draft?.own.injured,200)
        XCTAssertEqual(scanner.draft?.enemy.injured,400)
        XCTAssertTrue(scanner.draft?.own.overviewValid == true)
    }
}
