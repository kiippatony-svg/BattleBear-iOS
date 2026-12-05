import Foundation

/// Numeric evidence gate; never edits OCR values.
public enum BearVision {
    public enum Decision: String, Codable, Sendable { case accept = "ACCEPT", rescan = "RESCAN", incomplete = "INCOMPLETE" }
    public struct Review: Equatable, Sendable { public let decision: Decision; public let reasons: [String] }
    public static let stats = ["ia","id","il","ih","la","ld","ll","lh","ma","md","ml","mh"]
    public static func review(_ fields: [String: Double], independentReads: [String: [Double]] = [:]) -> Review {
        var missing: [String] = [], suspect: [String] = []
        for enemy in [false,true] {
            let sidePrefix = enemy ? "e" : ""
            let overview = enemy ? ["enemyOverviewTroops","enemyLosses","enemyInjured","enemyLightlyInjured","enemySurvivors"] : ["overviewTroops","losses","injured","lightlyInjured","survivors"]
            let keys = overview + ["inf","lan","mm"].map { sidePrefix+$0 }
            missing += keys.filter { fields[$0] == nil }
            let values = keys.compactMap { fields[$0] }
            if values.count == keys.count {
                if values.contains(where: { !$0.isFinite || $0 < 0 || $0.truncatingRemainder(dividingBy: 1) != 0 }) || values[0] <= 0 || values[0] > 20_000_000 {
                    suspect.append("\(sidePrefix) invalid counts")
                } else if values[1..<5].reduce(0,+) != values[0] || values[5..<8].reduce(0,+) != values[0] {
                    suspect.append("\(sidePrefix) inconsistent totals")
                }
            }
            let sk = stats.map { sidePrefix+$0 }
            missing += sk.filter { fields[$0] == nil }
            for k in sk {
                guard let v=fields[k] else { continue }
                if !v.isFinite || v < 0 { suspect.append("\(k) invalid"); continue }
                let peers=sk.filter { $0 != k && $0.last == k.last }.compactMap { fields[$0] }.filter { $0.isFinite && $0 > 0 }
                let confirmed=(independentReads[k] ?? []).filter { $0.isFinite && abs($0-v) < 0.00001 }.count >= 2
                if peers.count == 2, let minimum=peers.min(), minimum >= 100, v < minimum * 0.05, !confirmed {
                    suspect.append("\(k) isolated low statistic")
                }
            }
        }
        if !suspect.isEmpty { return Review(decision:.rescan,reasons:suspect+missing) }
        if !missing.isEmpty { return Review(decision:.incomplete,reasons:missing) }
        return Review(decision:.accept,reasons:[])
    }
}
