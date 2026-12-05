import Foundation

public enum OpponentIntelligence {
    public struct Battle: Sendable {
        public let record: LearningRecord
        public let sessionId: String?
        public init(record: LearningRecord, sessionId: String? = nil) { self.record=record; self.sessionId=sessionId }
    }
    private static func style(_ f: Formation) -> String {
        if f.infantry >= 55 { return "INF-heavy" }
        if f.lancer >= 45 { return "Lancer-heavy" }
        if f.marksman >= 50 { return "MM-heavy" }
        return "Mixed"
    }
    private static func bucket(_ f: Formation) -> String {
        let a=((f.infantry+2)/5)*5, b=((f.lancer+2)/5)*5
        return "\(a)/\(b)/\(100-a-b)"
    }
    private static func dominant(_ values: [String]) -> (key:String,count:Int)? {
        var counts: [String:Int]=[:], order: [String]=[]
        for key in values { if counts[key]==nil { order.append(key) }; counts[key,default:0]+=1 }
        var best: (key:String,count:Int)?
        for key in order { if best == nil || counts[key]! > best!.count { best=(key,counts[key]!) } }
        return best
    }
    private static func confidence(_ n: Int, _ share: Double) -> String {
        if n >= 6 && share >= 0.70 { return "HIGH" }
        if n >= 4 && share >= 0.60 { return "MEDIUM" }
        return n >= 3 ? "EARLY" : "LOW"
    }
    private static func named(_ rows:[Battle]) -> [Battle] {
        rows.filter { !($0.record.opponentName ?? "").trimmingCharacters(in:.whitespacesAndNewlines).isEmpty }
    }
    private static func tendency(_ rows:[Battle]) -> (String,String?) {
        let d=dominant(rows.map { style($0.record.enemy) }), b=dominant(rows.map { bucket($0.record.enemy) })
        let share=Double(d?.count ?? 0)/Double(max(1,rows.count))
        return ("Tendency: \(d?.key ?? "Mixed") • \(confidence(rows.count,share)) confidence",b.map{"\($0.count)/\(rows.count) recent around ~\($0.key)"})
    }
    /// Rows must be in chronological order, as in Android history.
    public static func profiles(_ battles:[Battle], limit:Int=6) -> [String] {
        var groups:[String:[Battle]]=[:], names:[String]=[]
        for row in named(battles) {
            let name=row.record.opponentName!
            if groups[name]==nil { names.append(name) }
            groups[name,default:[]].append(row)
        }
        let ordered=names.enumerated().sorted { a,b in
            let x=groups[a.element]!.count, y=groups[b.element]!.count
            return x==y ? a.offset<b.offset : x>y
        }.prefix(max(0,limit))
        return ordered.map { entry in
            let name=entry.element, rows=Array(groups[name]!.suffix(8))
            let t=tendency(rows), wins=rows.filter { $0.record.victory }.count
            let attack=rows.filter { $0.record.role.uppercased()=="ATTACK" }.count
            var lines=[name,t.0]
            if let b=t.1 { lines.append(b.replacingOccurrences(of:" recent around",with:" recent battles around")) }
            lines.append("Observed \(rows.count) • our results \(wins) W / \(rows.count-wins) L • ATK \(attack) / DEF \(rows.count-attack)")
            return lines.joined(separator:"\n")
        }
    }
    public static func latestTendency(_ battles:[Battle]) -> String {
        let rows=named(battles)
        guard let latest=rows.last, let name=latest.record.opponentName else { return "No opponent profile yet. Scan new reports to build pattern memory." }
        let t=tendency(Array(rows.filter { $0.record.opponentName==name }.suffix(8)))
        return "Opponent: \(name)\n\(t.0)\n\(t.1 ?? "")"
    }
    public static func sessionSummary(_ battles:[Battle], sessionId:String?=nil, activeSessionId:String?=nil) -> String {
        guard let id=sessionId ?? activeSessionId else { return "No SVS session data." }
        let rows=battles.filter { $0.sessionId==id }
        if rows.isEmpty { return "Session \(id) is active. No validated battles captured yet." }
        let wins=rows.filter { $0.record.victory }.count
        let names=Set(rows.compactMap { $0.record.opponentName })
        let d=dominant(rows.map { style($0.record.enemy) })
        var result="Session \(id)\nValidated battles \(rows.count) • \(wins) W / \(rows.count-wins) L\nOpponents \(names.count)"
        if let d=d { result += " • most common \(d.key) (\(d.count)/\(rows.count))" }
        return result
    }
}
