import Foundation

/// Separate experimental count/stat shadow found in the supplied Android archive.
/// Does not write any learning data or modify the existing production model.
public enum AcademyScannerShadow {
    public struct Result: Sendable {
        public let formation: Formation
        public let score, baseline, worst, secondary: Double
    }
    private static let base: [[Double]]=[[19,28,18,27],[28,21,26,20],[30,21,27,20]]
    private struct Profile { let mix, damage, hp, reduction: Double }
    private static let profiles: [Profile] = [
        .init(mix:0,damage:0,hp:0,reduction:0), .init(mix:0.25,damage:0.05,hp:0.05,reduction:0.03),
        .init(mix:0.5,damage:0.1,hp:0.1,reduction:0.075), .init(mix:0.75,damage:0.15,hp:0.15,reduction:0.1),
        .init(mix:1,damage:0.2,hp:0.2,reduction:0.15), .init(mix:0.5,damage:0.2,hp:0,reduction:0)
    ]
    public static func forms(attack: Bool) -> [Formation] {
        var result: [Formation]=[]
        for i in stride(from:attack ? 15 : 40,through:attack ? 60 : 65,by:5) {
            for l in stride(from:10,through:45,by:5) {
                let m=100-i-l
                if (attack ? 15...60 : 10...50).contains(m) { result.append(Formation(i,l,m)) }
            }
        }
        return result
    }
    private static func battle(_ r: LearningRecord, _ f: Formation, _ p: Profile) -> (Double,Double) {
        var a=f.parts.map { Double($0)*Double(r.ownTroops)/100 }
        var b=r.enemy.parts.map { Double($0)*Double(r.enemyTroops)/100 }
        func stats(_ values:[Double],_ mix:Double) -> [[Double]] {
            var output = Array(repeating: Array(repeating: 0.0, count: 4), count: 3)
            for i in 0..<3 {
                for j in 0..<4 {
                    let reference = base[i][j] + 3.0*mix
                    let multiplier = 1.0 + values[i*4+j]/100.0
                    output[i][j] = reference*multiplier
                }
            }
            return output
        }
        let sa=stats(r.ownStats,0), sb=stats(r.enemyStats,p.mix)
        func damage(_ x:[Double],_ y:[Double],_ s:[[Double]],_ t:[[Double]],_ enemyAttacks:Bool,_ turn:Int) -> [Double] {
            var d=[0.0,0.0,0.0]
            guard let front=y.firstIndex(where:{$0>1e-8}) else { return d }
            for i in 0..<3 where x[i]>0 {
                let targets: [(Int,Double)] = i==1 && y[2]>0 && front != 2 ? [(front,0.8),(2,0.2)] : [(front,1)]
                for (j,w) in targets {
                    var boost=1.0, guardFactor=1.0
                    if enemyAttacks {
                        boost *= 1+p.damage
                        if i==2 {
                            if x[1]>0 { boost *= 1+0.1*p.mix }
                            if (turn+1)%5==0 { boost *= 1+0.2*p.mix }
                        }
                    } else {
                        guardFactor *= (1-p.reduction)/(1+p.hp)
                        if turn<5 && y[0]>0 { guardFactor *= 1-0.1*p.mix }
                        if j==0 && y[1]>0 { guardFactor *= 1-0.1*p.mix }
                    }
                    let marksman:Double=i==2 ? 1.1 : 1
                    let counter:Double=(i+1)%3==j ? 1.1 : 1
                    let lancerGuard:Double=j==0 && i==1 ? 1.1 : 1
                    let hit=boost*guardFactor*0.08*x[i]*w*marksman*counter/lancerGuard
                    d[j] += hit*s[i][0]*s[i][2]/(t[j][1]*t[j][3])
                }
            }
            return d
        }
        for turn in 0..<30 {
            guard a.contains(where:{$0>1e-8}), b.contains(where:{$0>1e-8}) else { break }
            let da=damage(b,a,sb,sa,true,turn), db=damage(a,b,sa,sb,false,turn)
            for i in 0..<3 { a[i]=max(0,a[i]-da[i]); b[i]=max(0,b[i]-db[i]) }
        }
        return (a.reduce(0,+)/Double(r.ownTroops),b.reduce(0,+)/Double(r.enemyTroops))
    }
    public static func evaluate(_ r: LearningRecord) -> Result? {
        guard let report=BearShadow.report(r), r.ownTroops<=20_000_000, r.enemyTroops<=20_000_000,
              (r.ownStats+r.enemyStats).allSatisfy({$0<=100_000}) else { return nil }
        let attack=report.objective == .attack
        func average(_ values:[Double])->Double { values.reduce(0,+)/Double(values.count) }
        func score(_ f:Formation)->Result {
            let outcomes=profiles.map { battle(r,f,$0) }
            let values=outcomes.map { attack ? 1-$0.1 : $0.0 }
            return Result(formation:f,score:average(values),baseline:0,worst:values.min()!,
                secondary:average(outcomes.map { attack ? $0.0 : 1-$0.1 }))
        }
        let baseline=score(r.own).score
        let ranked=forms(attack:attack).map(score).enumerated().sorted { a,b in
            if a.element.score != b.element.score { return a.element.score > b.element.score }
            if a.element.secondary != b.element.secondary { return a.element.secondary > b.element.secondary }
            return a.offset < b.offset
        }.map { $0.element }
        guard let best=ranked.first else { return nil }
        let rounded=ranked.first { $0.formation.parts.allSatisfy { $0%10==0 } }
        let chosen:Result
        if let rounded=rounded,best.score-rounded.score<=0.02 { chosen=rounded } else { chosen=best }
        return Result(formation:chosen.formation,score:chosen.score,baseline:baseline,worst:chosen.worst,secondary:chosen.secondary)
    }
}
