import Foundation

/// Offline model priors; not verified game formulas.
public enum BearKnowledge {
    public static let version = "1.0.0"
    public enum Troop: Int, CaseIterable, Sendable { case infantry, lancer, marksman }
    public enum Evidence: String, Sendable { case userPrior, modelAssumption, appPolicy, unknown }
    public struct Rule: Sendable { public let id, description: String; public let evidence: Evidence }
    public static let rules: [Rule] = [
        .init(id:"counter.user", description:"Infantry counters lancers; lancers counter marksmen; marksmen counter infantry", evidence:.userPrior),
        .init(id:"counter.legacy", description:"Legacy simulator counter behavior retained until independently tested", evidence:.modelAssumption),
        .init(id:"frontline", description:"Legacy simulator targets infantry, then lancers, then marksmen", evidence:.modelAssumption),
        .init(id:"stats", description:"Offense uses attack times lethality; durability uses defense times health", evidence:.modelAssumption),
        .init(id:"base", description:"Legacy simulator uses equal T11 FC10 bases; actual tiers unknown", evidence:.modelAssumption),
        .init(id:"attack", description:"Maximize enemy removals", evidence:.appPolicy),
        .init(id:"defense", description:"Minimize own removals", evidence:.appPolicy),
        .init(id:"skills", description:"Hero, pet and Helios skill effects are not separately quantified", evidence:.unknown)
    ]
    public static func counters(_ attacker: Troop, _ target: Troop) -> Bool { (attacker.rawValue+1)%3 == target.rawValue }
    public struct Stats: Sendable {
        public let attack, defense, lethality, health: Double
        public init(attack: Double, defense: Double, lethality: Double, health: Double) {
            precondition([attack,defense,lethality,health].allSatisfy { $0.isFinite && $0 >= 0 })
            self.attack=attack; self.defense=defense; self.lethality=lethality; self.health=health
        }
        public var offense: Double { (1+attack/100)*(1+lethality/100) }
        public var durability: Double { (1+defense/100)*(1+health/100) }
    }
    public static func shares(_ counts: [Int64]) -> [Double] {
        precondition(counts.count == 3 && counts.allSatisfy { $0 >= 0 })
        let total=counts.map(Double.init).reduce(0,+)
        precondition(total > 0)
        return counts.map { Double($0)/total }
    }
    public static func counterFeature(own: [Int64], enemy: [Int64]) -> Double {
        let a=shares(own), b=shares(enemy)
        return Troop.allCases.reduce(0.0) { sum,x in
            sum + Troop.allCases.reduce(0.0) { row,y in
                let sign: Double = counters(x,y) ? 1 : counters(y,x) ? -1 : 0
                return row + a[x.rawValue]*b[y.rawValue]*sign
            }
        }
    }
}
