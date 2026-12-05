import XCTest
@testable import BattleBearCore
final class SensitivityTests:XCTestCase {
 func testProbes(){let f=Formation(50,20,30);let r=FormationReport(own:f,enemy:f,ownTroops:1000,enemyTroops:1000,ownStats:Array(repeating:100,count:12),enemyStats:Array(repeating:100,count:12),objective:.attack);let result=InputSensitivity.check(r,selected:f,forms:[]);XCTAssertEqual(result?.checks,58);XCTAssertEqual(result?.minGain,0);XCTAssertEqual(result?.maxGain,0);XCTAssertEqual(result?.sensitive,false)}
 func testInvalid(){let f=Formation(50,20,30);let r=FormationReport(own:f,enemy:f,ownTroops:0,enemyTroops:1000,ownStats:[],enemyStats:[],objective:.attack);XCTAssertNil(InputSensitivity.check(r,selected:f,forms:[]))}
}
