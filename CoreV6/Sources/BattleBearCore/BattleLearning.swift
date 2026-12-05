import Foundation
public struct LearningRecord: Codable, Equatable, Sendable {
 public var opponentName: String? = nil
 public var timestamp: String, role: String, victory: Bool, own: Formation, enemy: Formation
 public var ownTroops: Int64, enemyTroops: Int64, ownInjured: Int64, enemyInjured: Int64
 public var ownSurvivors: Int64?, enemySurvivors: Int64?, avgStatGap: Double?
 public var ownStats: [Double], enemyStats: [Double], captureRoute: String, battleType: String
 public init(timestamp: String, role: String, victory: Bool, own: Formation, enemy: Formation, ownTroops: Int64, enemyTroops: Int64, ownInjured: Int64 = 0, enemyInjured: Int64 = 0, ownSurvivors: Int64? = nil, enemySurvivors: Int64? = nil, avgStatGap: Double? = nil, ownStats: [Double] = [], enemyStats: [Double] = [], captureRoute: String = "HISTORY", battleType: String = "UNKNOWN") { self.timestamp=timestamp; self.role=role; self.victory=victory; self.own=own; self.enemy=enemy; self.ownTroops=ownTroops; self.enemyTroops=enemyTroops; self.ownInjured=ownInjured; self.enemyInjured=enemyInjured; self.ownSurvivors=ownSurvivors; self.enemySurvivors=enemySurvivors; self.avgStatGap=avgStatGap; self.ownStats=ownStats; self.enemyStats=enemyStats; self.captureRoute=captureRoute; self.battleType=battleType }
 public var completeRemovals: Bool { removed(ownTroops,ownInjured,ownSurvivors) != nil && removed(enemyTroops,enemyInjured,enemySurvivors) != nil }
 private func removed(_ total:Int64,_ injured:Int64,_ survivors:Int64?) -> Int64? { guard total>0, let s=survivors, s>=0,s<=total,injured>=0,injured<=total-s else{return nil};return total-s }
 public var objectiveValue: Double? { switch role.uppercased(){case "ATTACK": return removed(enemyTroops,enemyInjured,enemySurvivors).map{Double($0)/Double(enemyTroops)};case "DEFENSE":return removed(ownTroops,ownInjured,ownSurvivors).map{1-Double($0)/Double(ownTroops)};default:return nil} }
}
public enum BattleLearning {
 public struct Confidence: Equatable { public let label:String; public let score,evidence,enemySimilarity,statSimilarity,consistency:Int }
 static func distance(_ a:Formation,_ b:Formation)->Int { zip(a.parts,b.parts).reduce(0){$0+abs($1.0-$1.1)} }
 public static func groups(_ records:[LearningRecord])->[[LearningRecord]] { var result:[[LearningRecord]]=[];for r in records.sorted(by:{$0.timestamp>$1.timestamp}) { if let i=result.firstIndex(where:{g in let a=g[0];return a.role==r.role && distance(a.enemy,r.enemy)<=20 && (a.avgStatGap == nil || r.avgStatGap == nil || abs(a.avgStatGap!-r.avgStatGap!)<=400)}) {result[i].append(r)}else{result.append([r])} };return result }
 public static func confidence(_ records:[LearningRecord])->Confidence { let n=records.count;guard let a=records.first else{return Confidence(label:"LOW",score:0,evidence:0,enemySimilarity:0,statSimilarity:0,consistency:0)};let e=n>=8 ? 45:n>=6 ? 40:n>=5 ? 35:n>=4 ? 30:n>=3 ? 25:n==2 ? 15:7
 func clamp(_ x:Double)->Double{min(1,max(0,x))};let d=Double(records.reduce(0){$0+distance(a.enemy,$1.enemy)})/Double(n);let enemy=Int((clamp(1-d/20)*25).rounded());let gaps=records.compactMap{$0.avgStatGap}.filter{$0.isFinite};var stat=gaps.count==1 ? 6:4;if gaps.count>=2 {let mean=gaps.reduce(0,+)/Double(gaps.count);let sd=sqrt(gaps.reduce(0){$0+pow($1-mean,2)}/Double(gaps.count));stat=Int((clamp(1-sd/400)*20).rounded())};let wins = records.filter{$0.victory}.count; let rate = Double(wins)/Double(n); let consistencyValue = abs(rate-0.5)*20.0; let c = n>=2 ? Int(consistencyValue.rounded()):2;let total=min(100,e+enemy+stat+c);return Confidence(label:total>=80 ? "HIGH":total>=60 ? "MEDIUM":total>=40 ? "EARLY":"LOW",score:total,evidence:e,enemySimilarity:enemy,statSimilarity:stat,consistency:c) }
}
