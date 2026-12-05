import Foundation
public enum BattleObjective: String, Codable, Sendable {
    case attack, defense
    public func score(_ own: Double, _ enemy: Double) -> Double {
        self == .attack ? 1-min(1,max(0,enemy)) : min(1,max(0,own))
    }
}
public struct FormationReport: Sendable {
    public let own, enemy: Formation
    public let ownTroops, enemyTroops: Int64
    public let ownStats, enemyStats: [Double]
    public let objective: BattleObjective
    public init(own: Formation, enemy: Formation, ownTroops: Int64, enemyTroops: Int64, ownStats: [Double], enemyStats: [Double], objective: BattleObjective) {
        self.own=own; self.enemy=enemy; self.ownTroops=ownTroops; self.enemyTroops=enemyTroops; self.ownStats=ownStats; self.enemyStats=enemyStats; self.objective=objective
    }
}
public struct DualFormationModel {
    public init() {}
    public static let version = "v123-counts-stats"
    public struct Score: Sendable { public let mean, min, max: Double; public let wins, losses, unresolved: Int; public let samples: [Double]; public let survivors: Double }
    public func valid(_ f: Formation) -> Bool { f.parts.allSatisfy{(0...100).contains($0)} && f.parts.reduce(0,+)==100 }
    public func usable(_ r: FormationReport) -> Bool { valid(r.own) && valid(r.enemy) && r.ownTroops>0 && r.enemyTroops>0 && [r.ownStats,r.enemyStats].allSatisfy{ $0.count==12 && $0.allSatisfy{$0.isFinite && $0>=0 && $0<1e40} } }
    public func automatic(_ f: Formation) -> Bool { valid(f) && (15...70).contains(f.infantry) && (5...40).contains(f.lancer) && (15...70).contains(f.marksman) }
    public func scoreFormation(_ f: Formation, _ r: FormationReport) -> Score? {
        guard valid(f), usable(r) else { return nil }
        let base: [[Double]] = [[19,28,18,27],[28,21,26,20],[30,21,27,20]]
        func indices(_ v: [Double], _ j: Int) -> [Double] { (0..<3).map { t in let x = 1.0 + v[t*4+j]/100.0; let z = 1.0 + v[t*4+j+2]/100.0; return x*z*base[t][j]*base[t][j+2] } }
        func matrix(_ a: [Double], _ d: [Double]) -> [Double] { (0..<9).map { n in let i=n/3,j=n%3; return a[i]/d[j]*((i+1)%3==j ? 1.1:1)/(i==1 && j==0 ? 1.1:1) } }
        let om=matrix(indices(r.ownStats,0),indices(r.enemyStats,1)), em=matrix(indices(r.enemyStats,0),indices(r.ownStats,1))
        let result=integrate(f.parts.map{Double($0)/100*Double(r.ownTroops)},r.enemy.parts.map{Double($0)/100*Double(r.enemyTroops)},om,em)
        let a=result.0.reduce(0,+)/Double(r.ownTroops), b=result.1.reduce(0,+)/Double(r.enemyTroops), value=r.objective.score(a,b)
        return Score(mean:value,min:value,max:value,wins:a>1e-9 && b<=1e-9 ? 1:0,losses:b>1e-9 && a<=1e-9 ? 1:0,unresolved:a>1e-9 && b>1e-9 ? 1:0,samples:[value],survivors:a)
    }
    public func evaluate(_ r: FormationReport) -> [Formation:Score] {
        guard usable(r) else { return [:] }
        var scores: [Formation:Score]=[:]
        for f in BattleCalculator().candidates()+[r.own] { scores[f]=scoreFormation(f,r) }
        func distance(_ f: Formation)->Int { zip(f.parts,r.own.parts).reduce(0){$0+abs($1.0-$1.1)} }
        let seeds=scores.keys.filter{automatic($0)}.sorted { a,b in
            if scores[a]!.mean != scores[b]!.mean { return scores[a]!.mean > scores[b]!.mean }
            if distance(a) != distance(b) { return distance(a)<distance(b) }
            return a.infantry == b.infantry ? a.lancer<b.lancer : a.infantry<b.infantry
        }.prefix(3)
        for s in Array(seeds)+[r.own] { for di in -4...4 { for dl in -4...4 { let dm = -di-dl; if abs(dm)>4 {continue}; let f=Formation(s.infantry+di,s.lancer+dl,s.marksman+dm); if automatic(f) && scores[f]==nil {scores[f]=scoreFormation(f,r)} } } }
        return scores
    }
    func integrate(_ own:[Double],_ enemy:[Double],_ om:[Double],_ em:[Double],maxStep:Double=0.05)->([Double],[Double]) {
        let scale=max(own.reduce(0,+),enemy.reduce(0,+)); var y=(own+enemy).map{$0/scale}; var h=maxStep
        func derivative(_ v:[Double],_ i:Int,_ j:Int)->[Double] { var d=Array(repeating:0.0,count:6); for t in 0..<3 {d[i]-=v[t+3]*em[t*3+i];d[j+3]-=v[t]*om[t*3+j]};return d }
        func step(_ v:[Double],_ dt:Double,_ i:Int,_ j:Int)->[Double] {
            let k1=derivative(v,i,j), k2=derivative(zip(v,k1).map{$0+dt*$1/2},i,j), k3=derivative(zip(v,k2).map{$0+dt*$1/2},i,j), k4=derivative(zip(v,k3).map{$0+dt*$1},i,j)
            var out=v; for t in 0..<6 {out[t]+=dt*(k1[t]+2*k2[t]+2*k3[t]+k4[t])/6};return out
        }
        for _ in 0..<20000 {
            for t in 0..<6 where y[t]<1e-12 {y[t]=0}
            guard let i=(0..<3).first(where:{y[$0]>0}),let j=(0..<3).first(where:{y[$0+3]>0}) else {break}
            let d=derivative(y,i,j);let boundary=min(d[i]<0 ? y[i] / -d[i] : .infinity,d[j+3]<0 ? y[j+3] / -d[j+3] : .infinity)
            if !boundary.isFinite {break};let dt=min(h,0.8*boundary);let full=step(y,dt,i,j);let half=step(step(y,dt/2,i,j),dt/2,i,j);let error=zip(full,half).map{abs($0-$1)}.max()!/15
            if !error.isFinite || half.contains(where:{!$0.isFinite}) {break};if error>1e-10 || half.contains(where:{$0<0}) {h=dt/2;continue};y=half;h=min(maxStep,dt*2)
        }
        return (y.prefix(3).map{$0*scale},y.suffix(3).map{$0*scale})
    }
}
