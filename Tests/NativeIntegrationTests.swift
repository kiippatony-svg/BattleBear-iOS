import Foundation
import XCTest
import BattleBearCore
@testable import BattleBear

final class NativeIntegrationTests: XCTestCase {
    private func report(_ time:String="2026-12-05 10:00:00") -> BattleRecord {
        var r=BattleRecord()
        r.timestamp=time;r.role = .attack;r.outcome = .victory;r.opponent="Opponent"
        r.mode = .city;r.captureRoute="BRAWLER";r.battleType="CITY"
        r.own=BattleSide(troops:1000,losses:100,injured:200,lightlyInjured:100,survivors:600,counts:[500,200,300])
        r.enemy=BattleSide(troops:1000,losses:200,injured:300,lightlyInjured:100,survivors:400,counts:[600,200,200])
        for (i,key) in BattleRecord.statKeys.enumerated() { r.own.stats[key]=Double(100+i);r.enemy.stats[key]=Double(200+i) }
        return r
    }
    func testNoHeroRequirementAndExactMapping() throws {
        let r=report()
        XCTAssertFalse(r.heroesSeen);XCTAssertFalse(r.expertsSeen);XCTAssertTrue(r.validated)
        let o=NativeAnalysis.observation(r)
        XCTAssertEqual(o.fields["inf"],500);XCTAssertEqual(o.fields["einf"],600)
        XCTAssertEqual(o.fields["il"],102);XCTAssertEqual(o.fields["emh"],211)
        XCTAssertEqual(o.captureRoute,"BRAWLER");XCTAssertEqual(o.battleType,"CITY")
        XCTAssertEqual(NativeAnalysis.review(r).decision,.accept)
        let record=try XCTUnwrap(NativeAnalysis.record(r))
        XCTAssertEqual(record.objectiveValue ?? -1,0.6,accuracy:1e-12)
        XCTAssertEqual(record.own.parts,[50,20,30])
    }
    func testMissingAndSuspiciousOCRCannotRecommend() {
        var r=report();r.own.stats["Infantry Attack"]=1
        XCTAssertTrue(r.validated)
        XCTAssertEqual(NativeAnalysis.review(r).decision,.rescan)
        XCTAssertNil(NativeAnalysis.record(r))
        XCTAssertEqual(NativeAnalysis.recommend(for:r,history:[]).source,"RESCAN")
        r.own.stats.removeValue(forKey:"Infantry Attack")
        XCTAssertEqual(NativeAnalysis.recommend(for:r,history:[]).source,"NONE")
    }
    func testChronologyAndRouteMapping() {
        var anchor=report()
        let earlier=report("2026-12-05 09:00:00"),later=report("2026-12-05 11:00:00")
        XCTAssertEqual(NativeAnalysis.earlier(anchor,history:[anchor,later,earlier]).map(\.timestamp),[earlier.timestamp])
        anchor.mode = .svs;anchor.sessionID="session"
        XCTAssertEqual(NativeAnalysis.observation(anchor).captureRoute,"SVS")
        XCTAssertEqual(NativeAnalysis.observation(anchor).svsSessionId,"session")
    }
    func testRatioLabUsesV156Arithmetic() {
        let enemy=BattleBear.Formation(10,40,50), own=BattleBear.Formation(50,5,45)
        let core=BattleCalculator()
        XCTAssertEqual(NativeAnalysis.labScore(own,enemy:enemy),core.practicalScore(BattleBearCore.Formation(50,5,45),BattleBearCore.Formation(10,40,50)))
        XCTAssertEqual(NativeAnalysis.labRank(enemy).map(\.values),core.rankAgainst(BattleBearCore.Formation(10,40,50)).map { $0.formation.parts })
    }
    func testProductionUsesUnmodifiedCore() throws {
        let anchor=report()
        let r=try XCTUnwrap(NativeAnalysis.record(anchor))
        let expected=BattleBearCore.FormationAdvisor.advise(r,history:[])
        let actual=NativeAnalysis.recommend(for:anchor,history:[])
        let selected=(expected.sensitivity?.sensitive ?? true) ? r.own : expected.decision.formation
        XCTAssertEqual(actual.formation?.values,selected.parts)
        XCTAssertNotEqual(actual.source,"LAB")
        XCTAssertFalse(actual.note.isEmpty)
    }
    func testArchiveAndShadowDiagnostics() async throws {
        let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:dir) }
        let service=try NativeIntelligenceService(directory:dir)
        let latest=report(),earlier=report("2026-12-05 09:00:00"),later=report("2026-12-05 11:00:00")
        try await service.archive([earlier,latest,later])
        let diagnostic=try await service.diagnostics(for:latest,history:[earlier,latest,later])
        XCTAssertTrue(diagnostic.contains("Earlier training examples: 1"))
        XCTAssertTrue(diagnostic.contains("Formations evaluated: 188"))
        XCTAssertTrue(diagnostic.contains("shadow only"))
        let reloaded=try NativeIntelligenceService(directory:dir)
        let text=try await reloaded.diagnostics([])
        XCTAssertTrue(text.contains("Archived battles: 3"))
    }
    func testReopenAnomalyClearsOnlyDraftAndRequestsNewOCR() throws {
        var old=report();old.own.stats["Infantry Attack"]=1
        let scanner=ReportScanner();scanner.restore={_ in old}
        let frame=OCRFrame(tokens:[OCRToken(text:"Battle Overview",x:0.5,y:0.1),OCRToken(text:old.timestamp,x:0.5,y:0.05)],detectedRole:.attack)
        try scanner.consume(frame)
        XCTAssertNil(scanner.draft?.own.stats["Infantry Attack"])
        XCTAssertEqual(scanner.draft?.enemy.stats["Infantry Attack"],200)
        XCTAssertEqual(old.own.stats["Infantry Attack"],1)
    }
}
