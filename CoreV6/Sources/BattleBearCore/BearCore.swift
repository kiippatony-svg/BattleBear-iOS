import Foundation

/// Serialized, offline shadow controller. Never writes into production learning history.
public actor BearCore {
    private var memory: BearMemory
    public struct Intake: Sendable { public let review: BearVision.Review; public let archived: Bool }
    public struct Analysis: Sendable { public let ranking: BearTacticalAI.Ranking; public let trainingExamples: Int }
    public init(archiveURL: URL) throws { memory=try BearMemory(url:archiveURL) }
    public func ingest(_ report: BearObservation) throws -> Intake {
        let review=BearVision.review(report.fields)
        let archived: Bool
        if review.decision == .accept, report.status == "VALIDATED" { archived=try memory.archive([report]) > 0 }
        else { archived=false }
        return Intake(review:review,archived:archived)
    }
    @discardableResult public func migrate(_ reports: [BearObservation]) throws -> Int {
        try memory.archive(reports.filter { BearVision.review($0.fields).decision == .accept && $0.status == "VALIDATED" })
    }
    @discardableResult public func migrateAndroidJSON(_ data: Data) throws -> Int {
        try migrate(BearObservation.importAndroidJSON(data))
    }
    public func analyze(_ report: BearObservation) -> Analysis? {
        guard report.status == "VALIDATED", BearVision.review(report.fields).decision == .accept,
              !report.reportTs.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,
              let anchor=report.learningRecord else { return nil }
        let history=memory.observations.compactMap { row -> BearLearningAI.Example? in
            guard row.reportTs < report.reportTs, !row.reportTs.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,
                  row.status == "VALIDATED", BearVision.review(row.fields).decision == .accept,
                  let record=row.learningRecord else { return nil }
            return BearShadow.example(id:row.reportTs,record:record)
        }
        return Analysis(ranking:BearTacticalAI.rank(id:report.reportTs,anchor:anchor,history:history),trainingExamples:history.count)
    }
    public func archivedCount() -> Int { memory.count }
}

/// Await from a SwiftUI task after capture; provide an app-owned archive URL.
public struct BearIntegration: Sendable {
    public let core: BearCore
    public init(core: BearCore) { self.core=core }
    @discardableResult public func start(history: [BearObservation]) async throws -> Int { try await core.migrate(history) }
    public func capture(_ reports: [BearObservation]) async throws -> [BearCore.Intake] {
        var results: [BearCore.Intake]=[]
        for report in reports { results.append(try await core.ingest(report)) }
        return results
    }
    public func diagnostics(history: [BearObservation]) async throws -> String {
        try await core.migrate(history)
        let latest=history.filter { $0.status=="VALIDATED" }.max { $0.reportTs < $1.reportTs }
        let count=await core.archivedCount()
        var analysis: BearCore.Analysis?
        if let report=latest { analysis=await core.analyze(report) }
        func format(_ candidate: BearTacticalAI.Candidate?) -> String {
            candidate?.formation.parts.map { String($0) }.joined(separator:"/") ?? "Unavailable"
        }
        return """
        Mode: shadow only
        Archived battles: \(count)
        Report: \(latest?.reportTs ?? "None")
        Earlier training examples: \(analysis?.trainingExamples ?? 0)
        Formations evaluated: \(analysis?.ranking.candidates.count ?? 0)
        Baseline: \(format(analysis?.ranking.baselineBest))
        AI challenger: \(format(analysis?.ranking.shadowBest))

        Production recommendations unchanged.
        """
    }
}
