import Foundation

/// Shadow-only residual calibration. Objective fractions, not win probabilities.
public enum BearLearningAI {
    public static let version = "1.0-shadow"
    public struct Example: Codable, Equatable, Sendable {
        public let battleId, role, context: String
        public let features: [Double]
        public let baseline, actual: Double
        public init(battleId: String, role: String, context: String, features: [Double], baseline: Double, actual: Double) {
            self.battleId=battleId; self.role=role; self.context=context; self.features=features; self.baseline=baseline; self.actual=actual
        }
    }
    public struct Prediction: Equatable, Sendable { public let baseline, adjusted: Double; public let evidence: Int; public let weight: Double }
    public static func valid(_ e: Example) -> Bool {
        !e.battleId.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && ["ATTACK","DEFENSE"].contains(e.role) &&
        !e.context.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && !e.features.isEmpty &&
        e.features.allSatisfy { $0.isFinite && abs($0) <= 10 } && (0...1).contains(e.baseline) && (0...1).contains(e.actual)
    }
    public static func predict(_ query: Example, history: [Example]) -> Prediction {
        precondition(valid(query))
        var seen=Set<String>()
        struct Neighbor { let index: Int; let example: Example; let weight: Double }
        var eligible: [Neighbor] = []
        for (index,e) in history.enumerated() {
            guard valid(e), e.battleId != query.battleId, e.role == query.role, e.context == query.context,
                  e.features.count == query.features.count, seen.insert(e.battleId).inserted else { continue }
            var square: Double = 0
            for (a,b) in zip(e.features,query.features) {
                let delta = a-b
                square += delta*delta
            }
            let distance: Double = sqrt(square/Double(e.features.count))
            let w: Double = exp(-4.0*distance)
            if w >= 0.35 { eligible.append(Neighbor(index:index,example:e,weight:w)) }
        }
        let neighbors=eligible.sorted { a,b in
            a.weight == b.weight ? a.index < b.index : a.weight > b.weight
        }.prefix(20)
        var mass: Double = 0
        for neighbor in neighbors { mass += neighbor.weight }
        guard neighbors.count >= 5, mass >= 3 else {
            return Prediction(baseline:query.baseline,adjusted:query.baseline,evidence:neighbors.count,weight:0)
        }
        var weightedResidual: Double = 0
        for neighbor in neighbors {
            let delta=neighbor.example.actual-neighbor.example.baseline
            weightedResidual += neighbor.weight*delta
        }
        let residual: Double = weightedResidual/mass
        let weight: Double = min(0.2,mass/(mass+20.0))
        let adjusted: Double = min(1.0,max(0.0,query.baseline+weight*residual))
        return Prediction(baseline:query.baseline,adjusted:adjusted,evidence:neighbors.count,weight:weight)
    }
}
