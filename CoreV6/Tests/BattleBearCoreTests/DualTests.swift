import XCTest
@testable import BattleBearCore
final class DualTests: XCTestCase {
    func testObjectives() { XCTAssertEqual(BattleObjective.attack.score(0.7,0.2),0.8,accuracy:1e-12); XCTAssertEqual(BattleObjective.defense.score(0.7,0.2),0.7) }
    func testInvalid() { let r=FormationReport(own:Formation(50,20,30),enemy:Formation(50,20,30),ownTroops:100,enemyTroops:100,ownStats:[],enemyStats:[],objective:.attack); XCTAssertNil(DualFormationModel().scoreFormation(r.own,r)) }
    func testSymmetry() { let m=DualFormationModel(); let matrix=Array(repeating:1.0,count:9); let r=m.integrate([50,20,30],[50,20,30],matrix,matrix); XCTAssertEqual(r.0.reduce(0,+),r.1.reduce(0,+),accuracy:1e-8); XCTAssertTrue(r.0.allSatisfy{$0>=0 && $0.isFinite}) }
    func testScore() { let stats=Array(repeating:100.0,count:12); let r=FormationReport(own:Formation(50,20,30),enemy:Formation(50,20,30),ownTroops:200,enemyTroops:100,ownStats:stats,enemyStats:stats,objective:.attack); let s=DualFormationModel().scoreFormation(r.own,r)!; XCTAssertEqual(s.wins,1); XCTAssertEqual(s.mean,1,accuracy:1e-8) }
}
