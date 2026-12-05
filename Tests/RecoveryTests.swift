import XCTest
@testable import BattleBear

final class RecoveryTests: XCTestCase {
    private let time = "2026-10-12 10:00:00"
    private func overview(total: Int = 1000, omitLosses: Bool = false) -> OCRFrame {
        var tokens = [OCRToken(text: "Battle Overview",x: 0.5,y: 0.1),OCRToken(text: time,x: 0.5,y: 0.05),OCRToken(text: "Victory",x: 0.5,y: 0.15)]
        for (i,row) in [("Troops",total),("Losses",0),("Injured",200),("Lightly Injured",100),("Survivors",700)].enumerated() {
            if omitLosses && i == 1 { continue }
            let y = 0.3 + Double(i)*0.05
            tokens += [OCRToken(text: row.0,x: 0.5,y: y),OCRToken(text: String(row.1),x: 0.2,y: y),OCRToken(text: String(row.1),x: 0.8,y: y)]
        }
        return OCRFrame(tokens: tokens,detectedRole: .attack)
    }
    func testStrictNumericTokens() {
        for raw in ["Lv.11.0","7/9","abc123","1,2","-100","1.5","20:00","100%"] { XCTAssertNil(ReportScanner.integer(raw),raw) }
        for raw in ["1,000","1.000","1 000","1\u{00a0}000"] { XCTAssertEqual(ReportScanner.integer(raw),1000,raw) }
        XCTAssertEqual(ReportScanner.integer("0"),0)
        XCTAssertEqual(ReportScanner.percent("0%"),0)
        XCTAssertEqual(ReportScanner.percent("7,5%"),7.5)
        XCTAssertNil(ReportScanner.percent("nan%"))
        XCTAssertNil(ReportScanner.percent("-5%"))
    }
    func testOverviewRequiresExactChecksum() {
        var side = BattleSide(troops: 1000,losses: 0,injured: 200,lightlyInjured: 100,survivors: 699)
        XCTAssertFalse(side.overviewValid)
        side.survivors = 700; XCTAssertTrue(side.overviewValid)
        side.losses = -1; XCTAssertFalse(side.overviewValid)
    }
    func testMissingCasualtyRowDoesNotBecomeZero() throws {
        let scanner = ReportScanner()
        try scanner.consume(overview(omitLosses: true))
        XCTAssertFalse(scanner.draft?.own.overviewValid ?? true)
        XCTAssertNil(scanner.draft?.own.losses)
    }
    func testRepeatedTotalCorrectionAndContradictoryHistory() throws {
        var old = BattleRecord(); old.timestamp = time; old.mode = .city; old.sessionID = "original"
        old.own = BattleSide(troops: 900,losses: 0,injured: 200,lightlyInjured: 100,survivors: 700,counts: [400,200,300])
        let scanner = ReportScanner(); scanner.mode = .svs; scanner.restore = { _ in old }
        try scanner.consume(overview(total: 900))
        XCTAssertFalse(scanner.draft?.own.overviewValid ?? true)
        XCTAssertNil(scanner.draft?.own.counts)
        try scanner.consume(overview())
        XCTAssertEqual(scanner.draft?.own.troops,900,"Changing an observed total requires a second direct observation")
        try scanner.consume(overview())
        XCTAssertEqual(scanner.draft?.own.troops,1000)
        XCTAssertTrue(scanner.draft?.own.overviewValid ?? false)
        XCTAssertEqual(scanner.draft?.id,old.id)
        XCTAssertEqual(scanner.draft?.mode,.city)
        XCTAssertEqual(scanner.draft?.sessionID,"original")
    }
    func testNonfiniteAndNegativeStatsAreIncomplete() {
        var record = BattleRecord(); record.timestamp = time; record.role = .attack; record.outcome = .victory
        record.own = BattleSide(troops: 1000, losses: 0, injured: 200, lightlyInjured: 100, survivors: 700, counts: [400,200,400])
        record.enemy = record.own
        for key in BattleRecord.statKeys { record.own.stats[key] = 1500; record.enemy.stats[key] = 1600 }
        record.heroesSeen = true; record.expertsSeen = true
        record.own.stats["Infantry Attack"] = .infinity
        XCTAssertFalse(record.validated)
        record.own.prepareForRescan()
        XCTAssertNil(record.own.stats["Infantry Attack"])
        record.own.stats["Infantry Attack"] = -1
        XCTAssertFalse(record.validated)
        record.own.stats["Infantry Attack"] = 0
        XCTAssertTrue(record.validated)
    }
    func testSparseCountsRequireIndependentEvidenceAndChecksum() {
        XCTAssertNil(ReportScanner.resolveCounts([600,400],absent: nil,total: 1000))
        XCTAssertNil(ReportScanner.resolveCounts([600,300],absent: [false,true,false],total: 1000))
        XCTAssertNil(ReportScanner.resolveCounts([600,400],absent: [false,false,false],total: 1000))
        XCTAssertEqual(ReportScanner.resolveCounts([600,400],absent: [false,true,false],total: 1000),[600,0,400])
    }
    func testHeaderOffscreenAndSparseSecondObservation() throws {
        let scanner = ReportScanner(); try scanner.consume(overview())
        var tokens = [OCRToken(text: "Infantry",x: 0.1,y: 0.15),OCRToken(text: "Lancer",x: 0.1,y: 0.20),OCRToken(text: "Marksman",x: 0.1,y: 0.25)]
        tokens += [OCRToken(text: "600",x: 0.1,y: 0.4),OCRToken(text: "400",x: 0.3,y: 0.4),OCRToken(text: "300",x: 0.6,y: 0.4),OCRToken(text: "300",x: 0.75,y: 0.4),OCRToken(text: "400",x: 0.9,y: 0.4)]
        let frame = OCRFrame(tokens: tokens,detectedRole: nil,comparisonBars: [.mixed,.redOnly,.mixed])
        try scanner.consume(frame); XCTAssertNil(scanner.draft?.own.counts)
        try scanner.consume(frame)
        XCTAssertEqual(scanner.draft?.own.counts,[600,0,400])
        XCTAssertEqual(scanner.draft?.enemy.counts,[300,300,400])
    }
    func testTimeoutRetiresOnlyItsOwnRequestAndBoundsRetry() throws {
        var lifecycle = CaptureLifecycle()
        let first = try XCTUnwrap(lifecycle.begin()); XCTAssertNil(lifecycle.begin())
        XCTAssertTrue(lifecycle.timeout(first)); XCTAssertFalse(lifecycle.stopped)
        let second = try XCTUnwrap(lifecycle.begin())
        XCTAssertFalse(lifecycle.complete(first)); XCTAssertEqual(lifecycle.active,second)
        XCTAssertFalse(lifecycle.timeout(first))
        XCTAssertTrue(lifecycle.timeout(second)); XCTAssertTrue(lifecycle.stopped)
        XCTAssertFalse(lifecycle.complete(second)); XCTAssertNil(lifecycle.begin())
    }
    func testStopRejectsLateCompletion() throws {
        var lifecycle = CaptureLifecycle(); let id = try XCTUnwrap(lifecycle.begin())
        lifecycle.stop(); XCTAssertFalse(lifecycle.complete(id)); XCTAssertFalse(lifecycle.timeout(id)); XCTAssertNil(lifecycle.begin())
    }
    func testPinnedResultDurationAndNewReport() {
        let start = Date(timeIntervalSince1970: 1000)
        for seconds in [3,6,10] {
            var result = ResultPresentation(); result.show(time: time,message: "TRY 20/10/70",seconds: seconds,now: start)
            XCTAssertEqual(result.display(scannerMessage: "SCANNING",reportTime: time,now: start.addingTimeInterval(Double(seconds)-0.1)),"TRY 20/10/70")
            XCTAssertEqual(result.display(scannerMessage: "READY",reportTime: nil,now: start.addingTimeInterval(1)),"TRY 20/10/70")
            XCTAssertEqual(result.display(scannerMessage: "SCANNING",reportTime: "different",now: start.addingTimeInterval(1)),"SCANNING")
            XCTAssertEqual(result.display(scannerMessage: "READY",reportTime: time,now: start.addingTimeInterval(Double(seconds))),"READY")
        }
    }
    func testPartialSaveClearsObsoleteGroupsWithoutChangingRoute() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let store = try SharedStore(directory: url)
        var old = BattleRecord(); old.timestamp = time; old.mode = .city; old.own.troops = 999; old.own.counts = [200,200,599]
        try store.save(old)
        var fresh = BattleRecord(); fresh.timestamp = time
        try store.save(fresh)
        let restored = try XCTUnwrap(store.report(timestamp: time))
        XCTAssertNil(restored.own.counts); XCTAssertNil(restored.own.troops)
        XCTAssertEqual(restored.id,old.id); XCTAssertEqual(restored.mode,.city)
    }
}
