import XCTest
@testable import BattleBearCore
final class CalculatorTests: XCTestCase {
    let c = BattleCalculator()
    func testCandidates() { XCTAssertEqual(c.candidates().count,188); XCTAssertEqual(Set(c.candidates()).count,188); XCTAssertTrue(c.candidates().allSatisfy{$0.parts.reduce(0,+)==100}) }
    func testCounter() { XCTAssertEqual(c.counterScore(Formation(100,0,0),Formation(0,100,0)),100); XCTAssertEqual(c.counterScore(Formation(100,0,0),Formation(0,0,100)),-100) }
    func testPenalty() { let f = Formation(80,10,10), e = Formation(40,30,30); XCTAssertEqual(c.practicalScore(f,e),c.counterScore(f,e)-30) }
    func testHistory() { let f = Formation(40,30,30); XCTAssertEqual(c.score(f,history: []),0); XCTAssertEqual(c.score(f,history:[BattleObservation(formation:f,victory:true,losses:100,kills:500,confidence:1)]),2) }
}
