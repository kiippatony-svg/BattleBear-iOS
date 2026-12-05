import Foundation
import CoreFoundation

/// Android v156 report fields and metadata. Ratios are the stored report percentages,
/// not OCR guesses. Optional original JSON preserves unmodeled metadata on migration.
public struct BearObservation: Codable, Equatable, Sendable {
    public let reportTs, status, role, result, captureRoute, battleType: String
    public let opponentName, svsSessionId: String?
    public let fields: [String: Double]
    public let originalJSON: Data?
    public init(reportTs: String, status: String, role: String, result: String,
                fields: [String:Double], captureRoute: String = "HISTORY", battleType: String = "UNKNOWN",
                opponentName: String? = nil, svsSessionId: String? = nil, originalJSON: Data? = nil) {
        self.reportTs=reportTs; self.status=status; self.role=role; self.result=result
        self.fields=fields; self.captureRoute=captureRoute; self.battleType=battleType
        self.opponentName=opponentName; self.svsSessionId=svsSessionId; self.originalJSON=originalJSON
    }
    public static func importAndroidJSON(_ data: Data) throws -> [BearObservation] {
        guard let rows=try JSONSerialization.jsonObject(with:data) as? [[String:Any]] else { throw BearMemory.ArchiveError.invalidImport }
        return try rows.map { row in
            func string(_ key: String, _ fallback: String = "") -> String { row[key] as? String ?? fallback }
            var fields: [String:Double]=[:]
            for (key,value) in row {
                if let n=value as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() { fields[key]=n.doubleValue }
            }
            return BearObservation(reportTs:string("reportTs"),status:string("status"),role:string("role"),result:string("result"),fields:fields,
                captureRoute:string("captureRoute","HISTORY"),battleType:string("battleType","UNKNOWN"),
                opponentName:row["opponentName"] as? String,svsSessionId:row["svsSessionId"] as? String,
                originalJSON:try JSONSerialization.data(withJSONObject:row,options:[.sortedKeys]))
        }
    }
    public var learningRecord: LearningRecord? {
        guard BearVision.review(fields).decision == .accept else { return nil }
        func ratio(_ k: String) -> Int? {
            // Android optInt defaults to 0; reject out-of-range conversion before Int().
            let v=fields[k] ?? 0
            guard v.isFinite, v >= 0, v <= 100 else { return nil }
            return Int(v)
        }
        guard let i=ratio("ip"), let l=ratio("lp"), let m=ratio("mp"),
              let ei=ratio("eip"), let el=ratio("elp"), let em=ratio("emp") else { return nil }
        let own=BearVision.stats.compactMap { fields[$0] }, enemy=BearVision.stats.compactMap { fields["e"+$0] }
        let gap=zip(own,enemy).reduce(0.0) { $0 + ($1.0-$1.1) }/Double(own.count)
        var record=LearningRecord(timestamp:reportTs,role:role,victory:result=="VICTORY",own:Formation(i,l,m),enemy:Formation(ei,el,em),
            ownTroops:Int64(fields["overviewTroops"]!),enemyTroops:Int64(fields["enemyOverviewTroops"]!),
            ownInjured:Int64(fields["injured"]!),enemyInjured:Int64(fields["enemyInjured"]!),
            ownSurvivors:Int64(fields["survivors"]!),enemySurvivors:Int64(fields["enemySurvivors"]!),
            avgStatGap:gap,ownStats:own,enemyStats:enemy,captureRoute:captureRoute,battleType:battleType)
        record.opponentName=opponentName
        return record
    }
}

/// Local versioned archive; first validated report wins per reportTs.
/// Owned by BearCore's actor; open only one core per archive URL.
public struct BearMemory {
    public enum ArchiveError: Error { case unsupportedVersion(Int), invalidImport, duplicateID }
    private struct Snapshot: Codable { let version: Int; let observations: [BearObservation] }
    private let url: URL
    private var rows: [String:BearObservation]
    public init(url: URL) throws {
        self.url=url
        rows=[:]
        if FileManager.default.fileExists(atPath:url.path) {
            let saved=try JSONDecoder().decode(Snapshot.self,from:Data(contentsOf:url))
            guard saved.version == 1 else { throw ArchiveError.unsupportedVersion(saved.version) }
            for row in saved.observations {
                guard rows[row.reportTs] == nil else { throw ArchiveError.duplicateID }
                rows[row.reportTs]=row
            }
        }
    }
    public var count: Int { rows.count }
    public var observations: [BearObservation] { rows.values.sorted { $0.reportTs < $1.reportTs } }
    @discardableResult public mutating func archive(_ observations: [BearObservation]) throws -> Int {
        var next=rows
        for row in observations where row.status == "VALIDATED" && !row.reportTs.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {
            if next[row.reportTs] == nil { next[row.reportTs]=row }
        }
        let added=next.count-rows.count
        guard added>0 else { return 0 }
        let encoder=JSONEncoder()
        encoder.outputFormatting=[.sortedKeys]
        let data=try encoder.encode(Snapshot(version:1,observations:next.values.sorted { $0.reportTs < $1.reportTs }))
        try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true)
        try data.write(to:url,options:.atomic)
        rows=next
        return added
    }
}
