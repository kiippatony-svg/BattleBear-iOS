import Foundation

public enum BearShadow {
    static func report(_ r: LearningRecord) -> FormationReport? {
        guard let objective=BattleObjective(rawValue:r.role.lowercased()) else { return nil }
        let report=FormationReport(own:r.own,enemy:r.enemy,ownTroops:r.ownTroops,enemyTroops:r.enemyTroops,ownStats:r.ownStats,enemyStats:r.enemyStats,objective:objective)
        return DualFormationModel().usable(report) ? report : nil
    }
    static func features(_ f: Formation, _ r: LearningRecord) -> [Double] {
        func clamp(_ n: Double) -> Double { min(10,max(-10,n)) }
        let shares=(f.parts+r.enemy.parts).map { Double($0)/100 }
        let ratio=clamp(log(Double(r.ownTroops)/Double(r.enemyTroops)))
        let stats=zip(r.ownStats,r.enemyStats).map { clamp(log((100+$0.0)/(100+$0.1))) }
        return shares+[ratio]+stats
    }
    public static func example(id: String, record r: LearningRecord) -> BearLearningAI.Example? {
        guard let actual=r.objectiveValue, let report=report(r),
              let baseline=DualFormationModel().scoreFormation(r.own,report)?.mean else { return nil }
        return .init(battleId:id,role:r.role,context:r.captureRoute,features:features(r.own,r),baseline:baseline,actual:actual)
    }
}

public enum BearTacticalAI {
    public struct Candidate: Equatable, Sendable {
        public let formation: Formation
        public let baseline, adjusted: Double
        public let evidence: Int
        public let weight: Double
    }
    public struct Ranking: Sendable { public let candidates: [Candidate]; public let baselineBest, shadowBest: Candidate? }
    public static func rank(id: String, anchor: LearningRecord, history: [BearLearningAI.Example]) -> Ranking {
        guard let r=BearShadow.report(anchor) else { return Ranking(candidates:[],baselineBest:nil,shadowBest:nil) }
        let model=DualFormationModel()
        var seen=Set<Formation>()
        let candidates=BattleCalculator().candidates().filter { seen.insert($0).inserted }.compactMap { f -> Candidate? in
            guard let baseline=model.scoreFormation(f,r)?.mean else { return nil }
            let query=BearLearningAI.Example(battleId:id,role:anchor.role,context:anchor.captureRoute,features:BearShadow.features(f,anchor),baseline:baseline,actual:baseline)
            // Invalid context is not silently coerced or eligible for calibration.
            guard BearLearningAI.valid(query) else { return nil }
            let p=BearLearningAI.predict(query,history:history)
            return Candidate(formation:f,baseline:baseline,adjusted:p.adjusted,evidence:p.evidence,weight:p.weight)
        }
        let eligible=candidates.filter { model.automatic($0.formation) }
        func best(_ score: (Candidate)->Double) -> Candidate? {
            eligible.reduce(nil as Candidate?) { current,next in
                if let current=current, score(current) >= score(next) { return current }
                return next
            }
        }
        let base=best { $0.baseline }, challenger=best { $0.adjusted }
        var shadow=base
        if let a=base, let b=challenger, a.weight>0, b.weight>0, b.adjusted-a.adjusted >= 0.015 { shadow=b }
        let sorted=candidates.enumerated().sorted { a,b in
            a.element.adjusted == b.element.adjusted ? a.offset < b.offset : a.element.adjusted > b.element.adjusted
        }.map { $0.element }
        return Ranking(candidates:sorted,baselineBest:base,shadowBest:shadow)
    }
}
