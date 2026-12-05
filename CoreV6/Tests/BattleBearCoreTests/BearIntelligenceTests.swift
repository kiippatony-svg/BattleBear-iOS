import Foundation
import XCTest
@testable import BattleBearCore

final class BearIntelligenceTests: XCTestCase {
    private func fields() -> [String:Double] {
        var f: [String:Double] = ["overviewTroops":1000,"losses":100,"injured":200,"lightlyInjured":100,"survivors":600,
            "enemyOverviewTroops":1000,"enemyLosses":200,"enemyInjured":300,"enemyLightlyInjured":100,"enemySurvivors":400,
            "inf":500,"lan":200,"mm":300,"einf":600,"elan":200,"emm":200,
            "ip":50,"lp":20,"mp":30,"eip":60,"elp":20,"emp":20]
        for k in BearVision.stats { f[k]=100; f["e"+k]=100 }
        return f
    }
    private func observation(_ id:String, status:String="VALIDATED", values:[String:Double]?=nil) -> BearObservation {
        BearObservation(reportTs:id,status:status,role:"ATTACK",result:"VICTORY",fields:values ?? fields(),opponentName:"Example",svsSessionId:"S1")
    }
    private func example(_ id:String, role:String="ATTACK", context:String="HISTORY", feature:Double=0, actual:Double=0.7) -> BearLearningAI.Example {
        .init(battleId:id,role:role,context:context,features:[feature],baseline:0.5,actual:actual)
    }
    func testKnowledge() {
        XCTAssertEqual(BearKnowledge.rules.count,8)
        XCTAssertTrue(BearKnowledge.counters(.infantry,.lancer))
        XCTAssertFalse(BearKnowledge.counters(.infantry,.marksman))
        XCTAssertEqual(BearKnowledge.counterFeature(own:[100,0,0],enemy:[0,100,0]),1)
        XCTAssertEqual(BearKnowledge.counterFeature(own:[0,100,0],enemy:[100,0,0]),-1)
        let s=BearKnowledge.Stats(attack:100,defense:200,lethality:50,health:100)
        XCTAssertEqual(s.offense,3); XCTAssertEqual(s.durability,6)
    }
    func testGateExactTotalsAndMissing() {
        let f=fields()
        XCTAssertEqual(BearVision.review(f).decision,.accept)
        var bad=f; bad["inf"]=499
        XCTAssertEqual(BearVision.review(bad).decision,.rescan)
        bad=f; bad["injured"]=200.5
        XCTAssertEqual(BearVision.review(bad).decision,.rescan)
        bad=f; bad.removeValue(forKey:"eia")
        XCTAssertEqual(BearVision.review(bad),.init(decision:.incomplete,reasons:["eia"]))
        bad["id"] = -.infinity
        XCTAssertEqual(BearVision.review(bad).decision,.rescan)
    }
    func testLowStatIndependentEvidence() {
        var f=fields(); f["ia"]=4
        XCTAssertEqual(BearVision.review(f).reasons,["ia isolated low statistic"])
        XCTAssertEqual(BearVision.review(f,independentReads:["ia":[4]]).decision,.rescan)
        XCTAssertEqual(BearVision.review(f,independentReads:["ia":[4,4.000001]]).decision,.accept)
        XCTAssertEqual(f["ia"],4)
    }
    func testResidualEvidenceAndDeduplication() {
        let q=example("target")
        let four=(0..<4).map{example(String($0))}
        let insufficient=BearLearningAI.predict(q,history:four+[four[0],q,example("def",role:"DEFENSE"),example("other",context:"LIVE"),example("far",feature:1)])
        XCTAssertEqual(insufficient.evidence,4); XCTAssertEqual(insufficient.weight,0); XCTAssertEqual(insufficient.adjusted,0.5)
        let five=four+[example("4")]
        let calibrated=BearLearningAI.predict(q,history:five)
        XCTAssertEqual(calibrated.evidence,5); XCTAssertEqual(calibrated.weight,0.2,accuracy:1e-12)
        XCTAssertEqual(calibrated.adjusted,0.54,accuracy:1e-12)
        let many=(0..<30).map { example(String($0)) }
        XCTAssertEqual(BearLearningAI.predict(q,history:many).evidence,20)
    }
    func testMinimumMass() {
        let q=example("target")
        let rows=(0..<5).map { example(String($0),feature:0.2) }
        let p=BearLearningAI.predict(q,history:rows)
        XCTAssertEqual(p.evidence,5); XCTAssertEqual(p.weight,0)
    }
    func testImportAndFeatures() throws {
        var row:[String:Any]=fields()
        row["reportTs"]="2026-01-01"; row["role"]="ATTACK"; row["status"]="VALIDATED"; row["result"]="VICTORY"
        let imported=try BearObservation.importAndroidJSON(JSONSerialization.data(withJSONObject:[row]))
        let r=try XCTUnwrap(imported.first?.learningRecord)
        XCTAssertEqual(r.objectiveValue ?? -1,0.6,accuracy:1e-12)
        let e=try XCTUnwrap(BearShadow.example(id:r.timestamp,record:r))
        XCTAssertEqual(e.features.count,19)
        XCTAssertEqual(Array(e.features.prefix(7)),[0.5,0.2,0.3,0.6,0.2,0.2,0])
        XCTAssertNotNil(imported.first?.originalJSON)
    }
    func testRankingShadowFallback() throws {
        let r=try XCTUnwrap(observation("2026-01-01").learningRecord)
        let result=BearTacticalAI.rank(id:r.timestamp,anchor:r,history:[])
        XCTAssertEqual(result.candidates.count,188)
        XCTAssertEqual(result.baselineBest,result.shadowBest)
        XCTAssertTrue(result.candidates.allSatisfy{$0.baseline==$0.adjusted && $0.weight==0})
    }
    func testArchiveAndTemporalSeparation() async throws {
        let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:dir) }
        let url=dir.appendingPathComponent("bear.json"), core=try BearCore(archiveURL:url)
        var bad=fields(); bad["inf"]=1
        let added=try await core.migrate([observation("2026-01-01"),observation("2026-01-01"),observation("2026-01-02"),
            observation("2026-01-03"),observation("2026-01-04",status:"PENDING"),observation("2026-01-05",values:bad)])
        XCTAssertEqual(added,3)
        let duplicate=try await core.ingest(observation("2026-01-01"))
        XCTAssertFalse(duplicate.archived)
        let reloaded=try BearCore(archiveURL:url)
        let count=await reloaded.archivedCount()
        XCTAssertEqual(count,3)
        let analysis=await reloaded.analyze(observation("2026-01-02"))
        XCTAssertEqual(analysis?.trainingExamples,1)
        let invalid=await reloaded.analyze(observation("2026-01-06",values:bad))
        XCTAssertNil(invalid)
    }
    func testOpponentProfileAndSession() throws {
        let r=try XCTUnwrap(observation("2026-01-01").learningRecord)
        let rows=(0..<6).map { _ in OpponentIntelligence.Battle(record:r,sessionId:"S1") }
        XCTAssertTrue(OpponentIntelligence.profiles(rows)[0].contains("INF-heavy • HIGH confidence"))
        XCTAssertTrue(OpponentIntelligence.latestTendency(rows).contains("6/6 recent around ~60/20/20"))
        XCTAssertTrue(OpponentIntelligence.sessionSummary(rows,sessionId:"S1").contains("Validated battles 6 • 6 W / 0 L"))
    }
    func testAcademyShadow() throws {
        let r=try XCTUnwrap(observation("2026-01-01").learningRecord)
        let result=try XCTUnwrap(AcademyScannerShadow.evaluate(r))
        XCTAssertTrue(AcademyScannerShadow.forms(attack:true).contains(result.formation))
        XCTAssertTrue((0...1).contains(result.score))
        XCTAssertLessThanOrEqual(result.worst,result.score)
    }
}
