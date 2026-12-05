import Foundation

enum BattleEngine {
    // Formula and candidate enumeration preserved from Android 0.9.21.48.
    // This is a LAB heuristic, not a combat simulator or a victory probability.
    static let candidates: [Formation] = stride(from: 5, through: 90, by: 5).flatMap { i in
        stride(from: 0, through: 90, by: 5).compactMap { l in
            let m = 100 - i - l
            return (5...90).contains(m) ? Formation(i, l, m) : nil
        }
    }
    static func counterScore(_ a: Formation, _ b: Formation) -> Double {
        let favorable = a.infantry * b.lancer + a.lancer * b.marksman + a.marksman * b.infantry
        let unfavorable = b.infantry * a.lancer + b.lancer * a.marksman + b.marksman * a.infantry
        return Double(favorable - unfavorable) / 100
    }
    static func score(_ a: Formation, against b: Formation) -> Double {
        counterScore(a, b) - Double(a.values.reduce(0) { $0 + max(0, 20 - $1) + max(0, $1 - 65) }) * 2
    }
    static func rank(against enemy: Formation, limit: Int = 5) -> [Formation] {
        candidates.sorted { a, b in
            let sa = score(a, against: enemy), sb = score(b, against: enemy)
            if sa != sb { return sa > sb }
            let da = a.distance(to: Formation(33,33,34)), db = b.distance(to: Formation(33,33,34))
            return da != db ? da < db : candidates.firstIndex(of: a)! < candidates.firstIndex(of: b)!
        }.prefix(limit).map { $0 }
    }
    static func recommend(for anchor: BattleRecord, history: [BattleRecord]) -> Recommendation {
        guard anchor.validated, let enemy = anchor.enemy.formation else {
            return Recommendation(source: "NONE", confidence: "LOW", note: "Complete the report: \(anchor.missing.joined(separator: ", ")).")
        }
        let multiple = Double(anchor.enemy.troops ?? 0) / Double(max(1, anchor.own.troops ?? 0))
        if anchor.role == .attack && multiple >= 4 {
            return Recommendation(source: "FORCE GAP", confidence: "HIGH", note: String(format: "Enemy troops %.1f× ours. A formation change alone is not a reliable answer.", multiple))
        }
        let comparable = history.filter { r in
            r.validated && r.role == anchor.role && (r.enemy.formation?.distance(to: enemy) ?? 999) <= 20
        }
        let wins = Dictionary(grouping: comparable.filter { $0.outcome == .victory }, by: { $0.own.formation! })
        let ranked = wins.sorted { a, b in
            if a.value.count != b.value.count { return a.value.count > b.value.count }
            let aa = average(a.value.compactMap(injuryAdvantage)), ba = average(b.value.compactMap(injuryAdvantage))
            if aa != ba { return aa > ba }
            let ai = average(a.value.compactMap { $0.own.injuryRate }), bi = average(b.value.compactMap { $0.own.injuryRate })
            return ai != bi ? ai < bi : a.key.text < b.key.text
        }
        let forceNote = anchor.role == .attack && multiple >= 3 ? String(format: " Enemy troops %.1f× ours.", multiple) : ""
        if let evidence = ranked.first {
            let n = evidence.value.count
            let confidence = n >= 3 && comparable.count >= 4 ? "HIGH" : n >= 2 ? "MEDIUM" : "EARLY"
            return Recommendation(formation: evidence.key, source: "EVIDENCE", confidence: confidence,
                note: "\(n) observed wins against similar enemy ratios. Not a prediction; heroes, buffs and troop tiers may differ." + forceNote, comparableCount: comparable.count)
        }
        return Recommendation(formation: rank(against: enemy, limit: 1).first, source: "LAB", confidence: "EARLY",
            note: "Conservative \(candidates.count)-formation fallback. Test one change; no proven counter yet." + forceNote, comparableCount: comparable.count)
    }
    static func injuryAdvantage(_ r: BattleRecord) -> Double? {
        guard let a = r.own.injuryRate, let b = r.enemy.injuryRate else { return nil }; return b - a
    }
    static func average(_ numbers: [Double]) -> Double { numbers.isEmpty ? 0 : numbers.reduce(0,+) / Double(numbers.count) }

    static func statGap(_ record: BattleRecord) -> Double? {
        let values = BattleRecord.statKeys.compactMap { key -> Double? in
            guard let a = record.own.stats[key], let b = record.enemy.stats[key] else { return nil }; return a-b
        }
        return values.isEmpty ? nil : average(values)
    }
    static func contextGroups(_ records: [BattleRecord]) -> [[BattleRecord]] {
        var groups: [[BattleRecord]] = []
        for record in records.filter(\.validated).sorted(by: { $0.timestamp > $1.timestamp }) {
            let target = groups.firstIndex { group in
                guard let anchor = group.first, anchor.role == record.role,
                      let enemy = record.enemy.formation, let anchorEnemy = anchor.enemy.formation,
                      enemy.distance(to: anchorEnemy) <= 20 else { return false }
                if let a = statGap(anchor), let b = statGap(record) { return abs(a-b) <= 400 }
                return true
            }
            if let target { groups[target].append(record) } else { groups.append([record]) }
        }
        return groups
    }
    static func contextConfidence(_ records: [BattleRecord]) -> (label: String, score: Int) {
        guard let anchor = records.first, let enemy = anchor.enemy.formation else { return ("LOW",0) }
        let n = records.count
        let evidence = n >= 8 ? 45 : n >= 6 ? 40 : n >= 5 ? 35 : n >= 4 ? 30 : n >= 3 ? 25 : n == 2 ? 15 : 7
        let distance = average(records.compactMap { $0.enemy.formation.map { Double(enemy.distance(to: $0)) } })
        let similarity = Int((max(0,min(1,1-distance/20))*25).rounded())
        let gaps = records.compactMap(statGap)
        let mean = average(gaps)
        let sd = sqrt(average(gaps.map { ($0-mean)*($0-mean) }))
        let statSimilarity = gaps.count >= 2 ? Int((max(0,min(1,1-sd/400))*20).rounded()) : gaps.count == 1 ? 6 : 4
        let winRate = Double(records.filter { $0.outcome == .victory }.count)/Double(n)
        let consistency = n >= 2 ? Int((abs(winRate-0.5)*20).rounded()) : 2
        let total = evidence+similarity+statSimilarity+consistency
        return (total >= 80 ? "HIGH" : total >= 60 ? "MEDIUM" : total >= 40 ? "EARLY" : "LOW",total)
    }

    struct Comparison {
        var valid: Bool
        var limits: [String]
        var change: String
        var conclusion: String
        let nextTest = "Keep the same opponent, heroes, buffs, troop tier and total troops as close as possible. Change only your formation."
    }
    static func compare(_ a: BattleRecord, _ b: BattleRecord) -> Comparison {
        var limits: [String] = []
        if a.key == b.key { limits.append("Choose two different reports.") }
        if !a.validated || !b.validated { limits.append("Both reports must be complete.") }
        if a.normalizedOpponent.isEmpty || a.normalizedOpponent != b.normalizedOpponent { limits.append("The same opponent is not confirmed.") }
        if a.role != b.role { limits.append("Attack and defense cannot be compared as the same test.") }
        if a.enemy.formation != b.enemy.formation { limits.append("Enemy formation changed.") }
        if a.outcome != .defeat || b.outcome != .defeat { limits.append("This controlled comparison expects two defeats.") }
        if a.own.formation == b.own.formation { limits.append("Your formation did not change.") }
        var change = "\(a.own.formation?.text ?? "—") → \(b.own.formation?.text ?? "—")"
        if let x = a.own.injuryRate, let y = b.own.injuryRate { change += String(format: "\nOwn injured: %.1f%% → %.1f%% (%+.1f percentage points)", x, y, y-x) }
        let conclusion = limits.isEmpty ? "The injury result changed alongside your formation. This is useful observed evidence, not proof that the formation caused the change." : "These reports can be inspected side by side, but do not establish a controlled formation test."
        return Comparison(valid: limits.isEmpty, limits: limits, change: change, conclusion: conclusion)
    }
}
