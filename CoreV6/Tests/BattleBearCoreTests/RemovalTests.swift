import XCTest
@testable import BattleBearCore
final class RemovalTests:XCTestCase {
 func row(_ id:String,_ f:Formation,_ survivors:Int64)->LearningRecord {var r=LearningRecord(timestamp:id,role:"ATTACK",victory:false,own:f,enemy:Formation(50,20,30),ownTroops:1000,enemyTroops:1000,ownSurvivors:500,enemySurvivors:survivors,ownStats:Array(repeating:100,count:12),enemyStats:Array(repeating:100,count:12),battleType:"CITY");r.opponentName="Opponent";return r}
 func testOverride(){let a=Formation(50,20,30),b=Formation(40,20,40);let anchor=row("0",a,500);let history=(1...3).map{row("a\($0)",a,600)}+(1...3).map{row("b\($0)",b,300)};let advice=FormationAdvisor.Advice(formation:a,source:"MODEL_ESTIMATE",baselineScore:nil,proposedScore:nil,wins:0,losses:0,evidenceWeight:0);XCTAssertEqual(RemovalLearning.decide(anchor,history:history,model:advice).formation,b);XCTAssertEqual(RemovalLearning.decide(anchor,history:Array(history.prefix(5)),model:advice).formation,a)}
 func testDuplicates(){let f=Formation(50,20,30);let a=row("0",f,500),b=row("1",f,400);XCTAssertEqual(RemovalLearning.evidence(a,history:[b,b]).first?.count,1);XCTAssertTrue(RemovalLearning.evidence(a,history:[b,row("1",f,300)]).isEmpty)}
 func testStore() async throws {let url=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);defer{try? FileManager.default.removeItem(at:url)};let store=LearningStore(url:url);let r=row("0",Formation(50,20,30),500);try await store.save([r]);let loaded=try await store.load();XCTAssertEqual(loaded,[r])}
}
