import XCTest
@testable import BattleBearCore
final class LearningTests:XCTestCase {
 func record(_ id:String="1",_ role:String="ATTACK")->LearningRecord {LearningRecord(timestamp:id,role:role,victory:true,own:Formation(50,20,30),enemy:Formation(50,20,30),ownTroops:100,enemyTroops:100,ownInjured:10,enemyInjured:20,ownSurvivors:80,enemySurvivors:60,avgStatGap:0)}
 func testObjective(){XCTAssertEqual(record().objectiveValue!,0.4,accuracy:1e-10);XCTAssertEqual(record("2","DEFENSE").objectiveValue!,0.8,accuracy:1e-10);var r=record();r.enemySurvivors=95;XCTAssertNil(r.objectiveValue)}
 func testGroups(){XCTAssertEqual(BattleLearning.groups([record(),record("2"),record("3","DEFENSE")]).map{$0.count}.sorted(),[1,2])}
 func testConfidence(){XCTAssertEqual(BattleLearning.confidence([record()]).score,40);XCTAssertEqual(BattleLearning.confidence((0..<8).map{record(String($0))}).score,100)}
 func testSimilarity(){XCTAssertEqual(FormationAdvisor.similarity(record(),record()),0);XCTAssertEqual(FormationAdvisor.similarity(record(),record("2","DEFENSE")),0);XCTAssertEqual(FormationAdvisor.similarity(record(),record("2")),0.1715,accuracy:1e-10)}
 func testUnavailable(){XCTAssertEqual(FormationAdvisor.adviseNominal(record(),history:[]).source,"NONE")}
}
