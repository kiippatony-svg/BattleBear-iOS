import Foundation
public struct Formation: Codable, Hashable, Sendable {
    public let infantry: Int, lancer: Int, marksman: Int
    public init(_ infantry: Int, _ lancer: Int, _ marksman: Int) { self.infantry = infantry; self.lancer = lancer; self.marksman = marksman }
    public var parts: [Int] { [infantry, lancer, marksman] }
}
public struct BattleObservation {
    public let formation: Formation, victory: Bool, losses: Int64, kills: Int64, confidence: Double
    public init(formation: Formation, victory: Bool, losses: Int64, kills: Int64, confidence: Double) { self.formation = formation; self.victory = victory; self.losses = losses; self.kills = kills; self.confidence = confidence }
}
public struct BattleCalculator {
    public init() {}
    public func candidates(step: Int = 5) -> [Formation] {
        precondition(step > 0)
        return stride(from: 5, through: 90, by: step).flatMap { i in
            stride(from: 0, through: 90, by: step).compactMap { l in
                let m = 100-i-l
                return (5...90).contains(m) ? Formation(i,l,m) : nil
            }
        }
    }
    public func counterScore(_ c: Formation, _ e: Formation) -> Double {
        let favorable = c.infantry*e.lancer + c.lancer*e.marksman + c.marksman*e.infantry
        let unfavorable = e.infantry*c.lancer + e.lancer*c.marksman + e.marksman*c.infantry
        return Double(favorable-unfavorable)/100
    }
    public func practicalScore(_ c: Formation, _ e: Formation) -> Double {
        counterScore(c,e) - Double(c.parts.reduce(0) { $0 + max(0,$1-65) })*2
    }
    public func rankAgainst(_ enemy: Formation, limit: Int = 5) -> [(formation: Formation, score: Double)] {
        let ranked = candidates().enumerated().map { (index: $0.offset, formation: $0.element, score: practicalScore($0.element,enemy)) }.sorted { a,b in
            if a.score != b.score { return a.score > b.score }
            func distance(_ f: Formation) -> Int { abs(f.infantry-33)+abs(f.lancer-33)+abs(f.marksman-34) }
            let da = distance(a.formation), db = distance(b.formation)
            return da == db ? a.index < b.index : da < db
        }
        return ranked.prefix(max(0,limit)).map { ($0.formation,$0.score) }
    }
    public func score(_ c: Formation, history: [BattleObservation]) -> Double {
        var total = 0.0, weight = 0.0
        for r in history {
            let distance = zip(c.parts,r.formation.parts).reduce(0) { $0 + abs($1.0-$1.1) }
            let proximity = max(0.05,1-Double(distance)/150)
            let outcome = r.victory ? 1.0 : -0.35
            let efficiency = r.losses > 0 ? min(Double(r.kills)/Double(r.losses),5)/5 : 0
            let w = proximity * min(1,max(0,r.confidence))
            total += w*(outcome+efficiency); weight += w
        }
        return weight == 0 ? 0 : total/weight
    }
    public func recommend(_ history: [BattleObservation], limit: Int = 3) -> [(formation: Formation, score: Double)] {
        let values = candidates().enumerated().map { (index: $0.offset, formation: $0.element, score: score($0.element,history: history)) }
        let sorted = values.sorted { a,b in a.score == b.score ? a.index < b.index : a.score > b.score }
        return sorted.prefix(max(0,limit)).map { ($0.formation,$0.score) }
    }
}
