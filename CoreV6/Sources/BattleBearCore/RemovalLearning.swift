import Foundation
public enum RemovalLearning {
 public static let minimumReports = 3
 public struct Evidence: Equatable { public let formation: Formation; public let count: Int; public let mean, min, max: Double }
 public struct Decision { public let formation: Formation; public let status: String; public let reports: Int; public let baseline, observed: Double? }
 public static func compatible(_ a: LearningRecord, _ b: LearningRecord) -> Bool {
  let model = DualFormationModel()
  let name = (a.opponentName ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
  guard a.timestamp != b.timestamp, !b.timestamp.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, a.objectiveValue != nil, a.role.uppercased() == b.role.uppercased(), a.completeRemovals, b.completeRemovals, [a.own,a.enemy,b.own,b.enemy].allSatisfy({model.valid($0)}), a.captureRoute == b.captureRoute, !["UNKNOWN","OTHER",""].contains(a.battleType), a.battleType == b.battleType, !name.isEmpty, name == (b.opponentName ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), abs(Double(b.ownTroops)/Double(a.ownTroops)-1)<=0.10, abs(Double(b.enemyTroops)/Double(a.enemyTroops)-1)<=0.10, BattleLearning.distance(a.enemy,b.enemy)<=10 else {return false}
  let x=a.ownStats+a.enemyStats, y=b.ownStats+b.enemyStats
  guard x.count==24, y.count==24 else{return false}
  for (u,v) in zip(x,y) { guard u.isFinite,v.isFinite,u>=0,v>=0 else{return false}; let ratio:Double=(100.0+u)/(100.0+v); if abs(log(ratio))>log(1.10){return false} };return true
 }
 public static func evidence(_ anchor: LearningRecord, history: [LearningRecord]) -> [Evidence] {
  let unique = Dictionary(grouping: history, by: \.timestamp).values.compactMap { rows -> LearningRecord? in guard let first=rows.first, rows.allSatisfy({$0==first}) else{return nil};return first }.filter{compatible(anchor,$0)}
  return Dictionary(grouping:unique,by: \.own).compactMap { f,rows in let values=rows.compactMap(\.objectiveValue); guard let lo=values.min(),let hi=values.max() else{return nil};return Evidence(formation:f,count:values.count,mean:values.reduce(0,+)/Double(values.count),min:lo,max:hi) }
 }
 public static func decide(_ anchor: LearningRecord, history: [LearningRecord], model: FormationAdvisor.Advice) -> Decision {
  let rows=evidence(anchor,history:history), current=anchor.own
  let base=rows.first{$0.formation==current && $0.count>=minimumReports}
  let proposed=rows.first{$0.formation==model.formation && $0.count>=minimumReports}
  var selected=model.formation, status=base == nil ? "BASELINE_EVIDENCE_MISSING":"NO_CLEAR_HISTORY_PREFERENCE"
  if model.source != "NONE", let base=base {
   let better=rows.filter{$0.count>=minimumReports && $0.formation != current && DualFormationModel().automatic($0.formation) && $0.min>base.max}.sorted{ a,b in if a.mean != b.mean{return a.mean>b.mean};let da=BattleLearning.distance(a.formation,current),db=BattleLearning.distance(b.formation,current);if da != db{return da<db};return a.formation.parts.lexicographicallyPrecedes(b.formation.parts) }.first
   if let better=better {selected=better.formation;status="OBSERVED_BETTER"} else if let proposed=proposed,model.formation != current,base.min>proposed.max {selected=current;status="MODEL_VETOED"}
  }
  return Decision(formation:selected,status:status,reports:rows.reduce(0){$0+$1.count},baseline:base?.mean,observed:rows.first{$0.formation==selected}?.mean)
 }
}
/// Local atomic JSON snapshot; one actor owns each storage URL.
public actor LearningStore {
 private let url: URL
 public init(url: URL) {self.url=url}
 public func load() throws -> [LearningRecord] { do{return try JSONDecoder().decode([LearningRecord].self,from:Data(contentsOf:url))}catch let e as CocoaError where e.code == .fileReadNoSuchFile{return []} }
 public func save(_ records: [LearningRecord]) throws {let data=try JSONEncoder().encode(records);try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true);try data.write(to:url,options:.atomic)}
}
