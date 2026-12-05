import Foundation

enum BattleRole: String, Codable, CaseIterable, Sendable { case attack = "ATTACK", defense = "DEFENSE", unknown = "UNKNOWN" }
enum BattleOutcome: String, Codable, Sendable { case victory = "VICTORY", defeat = "DEFEAT", unknown = "UNKNOWN" }
enum BattleMode: String, Codable, CaseIterable, Sendable { case analyzer = "ANALYZER", svs = "SVS", city = "1 VS 1" }

struct Formation: Codable, Hashable, Identifiable, Sendable {
    var infantry: Int
    var lancer: Int
    var marksman: Int
    var id: String { text }
    var text: String { "\(infantry)/\(lancer)/\(marksman)" }
    var values: [Int] { [infantry, lancer, marksman] }
    var valid: Bool { values.allSatisfy { (0...100).contains($0) } && values.reduce(0, +) == 100 }
    func distance(to other: Formation) -> Int { zip(values, other.values).reduce(0) { $0 + abs($1.0 - $1.1) } }
    init(_ i: Int, _ l: Int, _ m: Int) { infantry = i; lancer = l; marksman = m }
    init?(text: String) {
        let parts = text.split(separator: "/").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
        guard parts.count == 3 else { return nil }
        self.init(parts[0], parts[1], parts[2])
        guard valid else { return nil }
    }
    static func from(counts: [Int]) -> Formation? {
        guard counts.count == 3, counts.allSatisfy({ $0 >= 0 && $0 <= 20_000_000 }), counts.reduce(0, +) > 0 else { return nil }
        let total = Double(counts.reduce(0, +))
        let i = Int((Double(counts[0]) * 100 / total).rounded())
        let l = min(100-i, Int((Double(counts[1]) * 100 / total).rounded()))
        return Formation(i, l, 100 - i - l)
    }
    var style: String { infantry >= 55 ? "INF-heavy" : lancer >= 45 ? "Lancer-heavy" : marksman >= 50 ? "MM-heavy" : "Mixed" }
}

struct BattleSide: Codable, Equatable, Sendable {
    var troops: Int?
    var losses: Int?
    var injured: Int?
    var lightlyInjured: Int?
    var survivors: Int?
    var counts: [Int]?
    var stats: [String: Double] = [:]
    var formation: Formation? { counts.flatMap(Formation.from) }
    var injuryRate: Double? {
        guard let troops, troops > 0, let injured else { return nil }
        return Double(injured) * 100 / Double(troops)
    }
    var overviewValid: Bool {
        guard let troops, troops > 0, troops <= 20_000_000, let losses, let injured, let lightlyInjured, let survivors else { return false }
        let values = [losses, injured, lightlyInjured, survivors]
        return values.allSatisfy { $0 >= 0 && $0 <= troops } && values.reduce(0,+) == troops
    }
    /// Discard whole contradictory numeric groups before rescanning, retaining metadata.
    mutating func prepareForRescan() {
        if !overviewValid { troops = nil; losses = nil; injured = nil; lightlyInjured = nil; survivors = nil }
        if !formationValid { counts = nil }
        stats = stats.filter { BattleRecord.statKeys.contains($0.key) && $0.value.isFinite && $0.value >= 0 }
    }
    var formationValid: Bool {
        guard let counts, counts.count == 3, let troops else { return false }
        return formation?.valid == true && counts.reduce(0,+) == troops
    }
}

struct BattleRecord: Codable, Identifiable, Equatable, Sendable {
    var id = UUID().uuidString
    var timestamp = ""
    var opponent = ""
    var role = BattleRole.unknown
    var outcome = BattleOutcome.unknown
    var own = BattleSide()
    var enemy = BattleSide()
    var heroesSeen = false
    var expertsSeen = false
    var gearSeen = false
    var mode = BattleMode.analyzer
    var sessionID: String?
    var capturedAt = Date()
    var captureRoute: String? = nil
    var battleType: String? = nil
    // A report is one timestamp+role, independent of how often it is opened.
    var key: String { "\(timestamp)|\(role.rawValue)" }
    var normalizedOpponent: String { opponent.lowercased().filter { $0.isLetter || $0.isNumber } }
    var missing: [String] {
        var result: [String] = []
        if timestamp.isEmpty { result.append("Time") }
        if outcome == .unknown { result.append("Result") }
        if role == .unknown { result.append("Side") }
        if !own.formationValid { result.append("OUR troops") }
        if !enemy.formationValid { result.append("ENEMY troops") }
        if !own.overviewValid || !enemy.overviewValid { result.append("Battle Overview") }
        if !Self.statKeys.allSatisfy({ own.stats[$0].map { $0.isFinite && $0 >= 0 } == true && enemy.stats[$0].map { $0.isFinite && $0 >= 0 } == true }) { result.append("Full stats") }
        return result
    }
    var validated: Bool { missing.isEmpty }
    static let statKeys = ["Infantry", "Lancer", "Marksman"].flatMap { troop in ["Attack", "Defense", "Lethality", "Health"].map { "\(troop) \($0)" } }
}

struct Recommendation: Equatable, Sendable {
    var formation: Formation?
    var source: String
    var confidence: String
    var note: String
    var comparableCount: Int = 0
    var headline: String { source == "EVIDENCE" ? "USE" : ["LAB","MODEL_ESTIMATE"].contains(source) ? "TRY" : source == "OBSERVED_BETTER" ? "USE" : "REVIEW" }
}

struct Hero: Codable, Identifiable {
    var name: String; var generation: Int; var troop: String
    var attack: String; var defense: String; var joiner: String; var details: String
    var id: String { name }
}
