import Foundation

/// Vision bounding boxes are converted to normalized top-left coordinates before entering here.
struct OCRToken { var text: String; var x: Double; var y: Double; var height: Double = 0.015 }
enum ComparisonBar { case blueOnly, redOnly, mixed }
struct OCRFrame {
    var tokens: [OCRToken]
    var detectedRole: BattleRole?
    // Only populated when all three labelled bars have independent pixel evidence.
    var comparisonBars: [ComparisonBar]? = nil
    var countRowGap: Double = 0.02
}

final class ReportScanner {
    private(set) var draft: BattleRecord?
    private(set) var status = "READY"
    private var lastReportAt = Date.distantPast
    private var formationVotes: [String: [String: Int]] = [:]
    private var overviewVotes: [String: [Int: Int]] = [:]
    private var sparseVotes: [String: Int] = [:]
    private var opponentVotes: [String: Int] = [:]
    var roleOverride: BattleRole?
    var mode = BattleMode.analyzer
    var captureRoute = "HISTORY"
    var sessionID: String?
    var restore: ((String) -> BattleRecord?)?
    var onSave: ((BattleRecord) throws -> Void)?

    func reset() {
        draft = nil; formationVotes = [:]; overviewVotes = [:]; opponentVotes = [:]
        sparseVotes = [:]; status = "READY"; lastReportAt = .distantPast
    }
    static func normalize(_ text: String) -> String { text.lowercased().filter { $0.isLetter } }
    static func timestamp(in text: String) -> String? {
        guard let range = text.range(of: #"20\d{2}[-./]\d{2}[-./]\d{2}\s+\d{2}:\d{2}:\d{2}"#, options: .regularExpression) else { return nil }
        return String(text[range]).replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ".", with: "-")
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
    }
    static func integer(_ raw: String) -> Int? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "O", with: "0").replacingOccurrences(of: "o", with: "0")
        guard s.range(of: #"^(?:[0-9]+|[0-9]{1,3}(?:[, .\u00a0][0-9]{3})+)$"#, options: .regularExpression) != nil,
              let n = Int(s.filter { $0.isNumber }), n <= 20_000_000 else { return nil }
        return n
    }
    static func percent(_ raw: String) -> Double? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard s.range(of: #"^\+?[0-9]{1,5}(?:\.[0-9]+)?\s*%$"#, options: .regularExpression) != nil,
              let v = Double(s.dropLast().trimmingCharacters(in: .whitespaces)), v.isFinite, v >= 0 else { return nil }
        return v
    }
    private func rowKind(_ raw: String) -> String? {
        let s = Self.normalize(raw)
        if s == "troops" || s == "totaltroops" { return "troops" }
        if s.contains("light") && s.contains("inj") { return "lightlyInjured" }
        if s == "losses" || s == "loss" { return "losses" }
        if s.contains("surviv") { return "survivors" }
        if s == "injured" || s == "injuries" { return "injured" }
        return nil
    }
    func consume(_ frame: OCRFrame, now: Date = Date()) throws {
        let tokens = frame.tokens
        let text = tokens.map(\.text).joined(separator: "\n")
        let lower = text.lowercased()
        let overview = lower.contains("battle overview")
        let incomingTime = Self.timestamp(in: text)
        let visible = frame.comparisonBars?.count == 3 || overview || lower.contains("troop power comparison") || lower.contains("stat bonuses") || lower.contains("hero comparison") || lower.contains("expert comparison") || tokens.contains { token in BattleRecord.statKeys.contains { token.text.lowercased().contains($0.lowercased()) } }
        guard visible else {
            if now.timeIntervalSince(lastReportAt) > 8 { reset() }
            return
        }
        lastReportAt = now
        if overview, let incomingTime, let current = draft, current.timestamp != incomingTime { reset(); lastReportAt = now }
        if draft == nil {
            // Never join a lower page or mail-list fragment to a previous report.
            guard overview, let incomingTime else { status = "WAITING • open report from top"; return }
            let saved = restore?(incomingTime)
            var record = saved ?? BattleRecord()
            record.own.prepareForRescan(); record.enemy.prepareForRescan()
            // Clear only anomalous stat rows in the draft on reopening; never invent replacement values.
            let suspect = NativeAnalysis.review(record).reasons
            for (key,short) in zip(BattleRecord.statKeys,["ia","id","il","ih","la","ld","ll","lh","ma","md","ml","mh"]) {
                if suspect.contains(short+" isolated low statistic") { record.own.stats.removeValue(forKey:key) }
                if suspect.contains("e"+short+" isolated low statistic") { record.enemy.stats.removeValue(forKey:key) }
            }
            record.timestamp = incomingTime
            if record.sessionID == nil { record.sessionID = sessionID }
            if saved == nil { record.mode = mode; record.captureRoute = captureRoute }
            draft = record
        }
        guard var record = draft else { return }
        if overview {
            if lower.contains("victory") { record.outcome = .victory }
            else if lower.contains("defeat") { record.outcome = .defeat }
            if let roleOverride, roleOverride != .unknown { record.role = roleOverride }
            else if record.role == .unknown, let role = frame.detectedRole { record.role = role }
        }
        record.heroesSeen = record.heroesSeen || lower.contains("hero comparison")
        record.expertsSeen = record.expertsSeen || lower.contains("expert comparison")
        record.gearSeen = record.gearSeen || lower.contains("chief gear comparison")

        let anchors = tokens.filter { rowKind($0.text) != nil && (0.30...0.70).contains($0.x) }
        for anchor in anchors {
            guard let kind = rowKind(anchor.text) else { continue }
            let near = tokens.filter { abs($0.y - anchor.y) <= max(0.009, anchor.height * 0.7) }
            for side in ["own", "enemy"] {
                let values = near.filter { side == "own" ? $0.x < 0.40 : $0.x > 0.60 }.compactMap { Self.integer($0.text) }
                if values.count == 1 {
                    let key = "\(side).\(kind)"
                    overviewVotes[key, default: [:]][values[0], default: 0] += 1
                    if overviewVotes[key, default: [:]].count > 8 {
                        overviewVotes[key] = Dictionary(uniqueKeysWithValues: overviewVotes[key]!.sorted { $0.value > $1.value }.prefix(8).map { ($0.key, $0.value) })
                    }
                }
            }
        }
        resolveOverview(&record.own, side: "own")
        resolveOverview(&record.enemy, side: "enemy")

        if overview, record.opponent.isEmpty,
           let headerY = tokens.first(where: { $0.text.lowercased().contains("battle overview") })?.y,
           let troopsY = anchors.first(where: { rowKind($0.text) == "troops" })?.y {
            let excluded = ["victory", "defeat", "attacker", "defender", "battle overview"]
            for token in tokens where token.x > 0.55 && token.y > headerY && token.y < troopsY {
                let s = token.text.trimmingCharacters(in: .whitespaces)
                if (3...48).contains(s.count), s.contains(where: \.isLetter), !excluded.contains(s.lowercased()), !s.contains("X:"), !s.contains("Y:") {
                    opponentVotes[s, default: 0] += 1
                }
            }
            if let best = opponentVotes.max(by: { $0.value < $1.value }), best.value >= 2 { record.opponent = best.key }
        }

        let powerY = tokens.first { $0.text.lowercased().contains("troop power comparison") }?.y
        let labels = ["infantry", "lancer", "marksman"].compactMap { name in
            tokens.first { $0.text.lowercased() == name && $0.x < 0.25 }
        }
        let completeBars = frame.comparisonBars?.count == 3 && labels.count == 3
        if powerY != nil || completeBars {
            let endY = tokens.first { $0.text.lowercased().contains("stat bonuses") }?.y ?? 1
            let bottomY = labels.map(\.y).max() ?? powerY ?? 0
            let numbers = tokens.filter { $0.y > bottomY + frame.countRowGap && $0.y < endY && Self.integer($0.text) != nil }
            for side in ["own", "enemy"] {
                let sideNumbers = numbers.filter { side == "own" ? $0.x < 0.5 : $0.x >= 0.5 }
                for seed in sideNumbers.sorted(by: { $0.y > $1.y }) {
                    let row = sideNumbers.filter { abs($0.y-seed.y) <= max(0.009, seed.height * 0.7) }.sorted { $0.x < $1.x }
                    let counts = row.compactMap { Self.integer($0.text) }
                    let total = side == "own" ? record.own.troops : record.enemy.troops
                    let absent = completeBars ? frame.comparisonBars?.map { side == "own" ? $0 == .redOnly : $0 == .blueOnly } : nil
                    guard let candidate = Self.resolveCounts(counts, absent: absent, total: total) else { continue }
                    if counts.count < 3 {
                        let key = side + candidate.map(String.init).joined(separator: "/")
                        sparseVotes[key, default: 0] += 1
                        if sparseVotes[key, default: 0] < 2 { break }
                    }
                    voteFormation(candidate, side: side)
                    break
                }
            }
        }
        resolveFormation(&record.own, side: "own")
        resolveFormation(&record.enemy, side: "enemy")
        for key in BattleRecord.statKeys {
            guard let anchor = tokens.first(where: { $0.text.lowercased().contains(key.lowercased()) }) else { continue }
            let near = tokens.filter { abs($0.y-anchor.y) <= max(0.009, anchor.height * 0.7) }
            let own = near.filter { $0.x < 0.40 }.compactMap { Self.percent($0.text) }
            let enemy = near.filter { $0.x > 0.60 }.compactMap { Self.percent($0.text) }
            if own.count == 1 && enemy.count == 1 {
                if record.own.stats[key] == nil { record.own.stats[key] = own[0] }
                if record.enemy.stats[key] == nil { record.enemy.stats[key] = enemy[0] }
            }
        }
        let changed = draft != record
        draft = record
        if record.validated {
            let review=NativeAnalysis.review(record)
            status=review.decision == .accept ? "RESULT • report saved" : "RESCAN • reopen report and read flagged stat rows"
        } else {
            status="SCANNING • missing \(record.missing.joined(separator: ", "))"
        }
        if changed { try onSave?(record) }
    }
    private func voteFormation(_ numbers: [Int], side: String) {
        guard numbers.count == 3 else { return }
        let key = numbers.map(String.init).joined(separator: "/")
        formationVotes[side, default: [:]][key, default: 0] += 1
        if formationVotes[side, default: [:]].count > 24 {
            formationVotes[side] = Dictionary(uniqueKeysWithValues: formationVotes[side]!.sorted { $0.value > $1.value }.prefix(24).map { ($0.key,$0.value) })
        }
    }
    private func resolveFormation(_ value: inout BattleSide, side: String) {
        guard !value.formationValid, let total = value.troops else { return }
        for item in (formationVotes[side] ?? [:]).sorted(by: { $0.value > $1.value }) {
            let counts = item.key.split(separator: "/").compactMap { Int($0) }
            if counts.count == 3 && counts.reduce(0,+) == total { value.counts = counts; return }
        }
    }
    static func resolveCounts(_ counts: [Int], absent: [Bool]?, total: Int?) -> [Int]? {
        guard !counts.isEmpty, counts.count <= 3, counts.allSatisfy({ (0...20_000_000).contains($0) }) else { return nil }
        if counts.count == 3 { return counts.reduce(0,+) > 0 ? counts : nil }
        guard let absent, absent.count == 3, let total, total > 0,
              absent.filter({ !$0 }).count == counts.count,
              counts.allSatisfy({ $0 > 0 }), counts.reduce(0,+) == total else { return nil }
        var index = 0
        return absent.map { missing in
            if missing { return 0 }
            defer { index += 1 }
            return counts[index]
        }
    }
    private func resolveOverview(_ value: inout BattleSide, side: String) {
        guard !value.overviewValid else { return }
        let totals = overviewVotes["\(side).troops"] ?? [:]
        if value.troops == nil { value.troops = totals.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.first?.key }
        let keys = ["losses", "injured", "lightlyInjured", "survivors"]
        // Missing rows are unknown, never manufactured zero values.
        let options = keys.map { key in (overviewVotes["\(side).\(key)"] ?? [:]).sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value } }
        var best: [Int]?, bestTotal: Int?, bestScore = -1
        for (total, votes) in totals.sorted(by: { $0.key < $1.key }) where total > 0 {
            guard total == value.troops || votes >= 2 else { continue }
            for a in options[0] { for b in options[1] { for c in options[2] { for d in options[3] {
                let score = votes+a.value+b.value+c.value+d.value
                if a.key+b.key+c.key+d.key == total && score > bestScore {
                    best = [a.key,b.key,c.key,d.key]; bestTotal = total; bestScore = score
                }
            } } } }
        }
        if let best, let bestTotal {
            value.troops = bestTotal; value.losses = best[0]; value.injured = best[1]
            value.lightlyInjured = best[2]; value.survivors = best[3]
            if !value.formationValid { value.counts = nil }
        }
    }
}
