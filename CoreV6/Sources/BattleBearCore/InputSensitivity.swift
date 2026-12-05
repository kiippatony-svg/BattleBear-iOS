import Foundation
public enum InputSensitivity {
 public struct Result { public let sensitive: Bool; public let checks: Int; public let challenger: Formation?; public let minGain,maxGain: Double }
 public static func check(_ r: FormationReport, selected: Formation, forms: [Formation]) -> Result? {
  let model=DualFormationModel(); guard model.usable(r),model.valid(selected) else{return nil}
  let pool=Array(Set(forms+[selected,r.own])).filter{model.valid($0)}.sorted{$0.parts.lexicographicallyPrecedes($1.parts)}
  var probes=[FormationReport](); var keys=Set<String>()
  func add(_ own:[Double],_ enemy:[Double],_ n:Int64,_ m:Int64,_ f:Formation){
   guard own != r.ownStats || enemy != r.enemyStats || n != r.ownTroops || m != r.enemyTroops || f != r.enemy else{return}
   let key="\(own)|\(enemy)|\(n)|\(m)|\(f.parts)"; guard keys.insert(key).inserted else{return}
   probes.append(FormationReport(own:r.own,enemy:f,ownTroops:n,enemyTroops:m,ownStats:own,enemyStats:enemy,objective:r.objective))
  }
  for side in 0...1 {for i in 0..<12 {for sign in [-5.0,5.0] {var a=r.ownStats,b=r.enemyStats;if side==0{a[i]=max(0,a[i]+sign)}else{b[i]=max(0,b[i]+sign)};add(a,b,r.ownTroops,r.enemyTroops,r.enemy)}}}
  for side in 0...1 {for factor in [0.99,1.01] {let n=side==0 ? r.ownTroops:r.enemyTroops;let v=Double(n)*factor;let changed=v>=Double(Int64.max) ? Int64.max:max(1,Int64(v));add(r.ownStats,r.enemyStats,side==0 ? changed:r.ownTroops,side==1 ? changed:r.enemyTroops,r.enemy)}}
  for i in 0..<3 {for j in 0..<3 where i != j && r.enemy.parts[j]>0 {var p=r.enemy.parts;p[i]+=1;p[j]-=1;add(r.ownStats,r.enemyStats,r.ownTroops,r.enemyTroops,Formation(p[0],p[1],p[2]))}}
  var lo=Double.infinity,hi = -Double.infinity;var challenger:Formation?;var checks=0
  for probe in probes {guard let chosen=model.scoreFormation(selected,probe),let base=model.scoreFormation(r.own,probe) else{continue};checks+=1;for (a,b) in zip(chosen.samples,base.samples){lo=min(lo,a-b);hi=max(hi,a-b)};let best=pool.filter{model.automatic($0) || $0==selected}.compactMap{f in model.scoreFormation(f,probe).map{(f,$0.mean)}}.max{$0.1<$1.1};if let best=best,best.0 != selected,best.1-chosen.mean>0.015,challenger==nil{challenger=best.0}}
  guard checks>0,lo.isFinite,hi.isFinite else{return nil};return Result(sensitive:challenger != nil || (selected != r.own && lo < -0.01),checks:checks,challenger:challenger,minGain:lo,maxGain:hi)
 }
}
extension FormationAdvisor {
 public struct IntegratedAdvice { public let nominal: Advice; public let decision: RemovalLearning.Decision; public let sensitivity: InputSensitivity.Result? }
 public static func advise(_ anchor:LearningRecord,history:[LearningRecord],shortlist:[Formation]=[]) -> IntegratedAdvice {
  let nominal=adviseNominal(anchor,history:history);let decision=RemovalLearning.decide(anchor,history:history,model:nominal)
  let sensitivity=BattleObjective(rawValue:anchor.role.lowercased()).flatMap{objective in InputSensitivity.check(FormationReport(own:anchor.own,enemy:anchor.enemy,ownTroops:anchor.ownTroops,enemyTroops:anchor.enemyTroops,ownStats:anchor.ownStats,enemyStats:anchor.enemyStats,objective:objective),selected:decision.formation,forms:shortlist+[nominal.formation])}
  return IntegratedAdvice(nominal:nominal,decision:decision,sensitivity:sensitivity)
 }
}
