import Foundation
import BattleBearCore

struct NativeReportRequest: Equatable, Sendable { let anchor: BattleRecord; let history: [BattleRecord] }

/// Maps native capture fields to the unmodified v156 core, without guessing missing OCR values.
enum NativeAnalysis {
    static func observation(_ report: BattleRecord) -> BearObservation {
        var fields: [String:Double] = [:]
        func put(_ key: String, _ value: Int?) { if let value { fields[key] = Double(value) } }
        func add(_ s: BattleSide, enemy: Bool) {
            let keys = enemy ? ["enemyOverviewTroops","enemyLosses","enemyInjured","enemyLightlyInjured","enemySurvivors"] :
                ["overviewTroops","losses","injured","lightlyInjured","survivors"]
            for (k,v) in zip(keys,[s.troops,s.losses,s.injured,s.lightlyInjured,s.survivors]) { put(k,v) }
            let prefix = enemy ? "e" : ""
            if let counts=s.counts, counts.count==3 {
                for (k,v) in zip(["inf","lan","mm"],counts) { put(prefix+k,v) }
            }
            if let formation=s.formation {
                for (k,v) in zip(["ip","lp","mp"],formation.values) { put(prefix+k,v) }
            }
            for (key,short) in zip(BattleRecord.statKeys,BearVision.stats) {
                if let v=s.stats[key] { fields[prefix+short]=v }
            }
        }
        add(report.own,enemy:false); add(report.enemy,enemy:true)
        let route = report.mode == .svs ? "SVS" : report.mode == .city ? "BRAWLER" : report.captureRoute ?? "HISTORY"
        return BearObservation(reportTs:report.timestamp,status:report.validated ? "VALIDATED" : "INCOMPLETE",
            role:report.role.rawValue,result:report.outcome.rawValue,fields:fields,captureRoute:route,battleType:report.battleType ?? "UNKNOWN",
            opponentName:report.opponent.isEmpty ? nil : report.opponent,svsSessionId:report.sessionID)
    }
    static func review(_ report: BattleRecord) -> BearVision.Review { BearVision.review(observation(report).fields) }
    static func eligible(_ report: BattleRecord) -> Bool { report.validated && review(report).decision == .accept }
    static func record(_ report: BattleRecord) -> LearningRecord? {
        guard eligible(report) else { return nil }
        return observation(report).learningRecord
    }
    static func earlier(_ anchor: BattleRecord, history: [BattleRecord]) -> [LearningRecord] {
        history.filter { $0.timestamp < anchor.timestamp }.compactMap(record)
    }
    static func labScore(_ own:Formation, enemy:Formation) -> Double {
        BattleCalculator().practicalScore(BattleBearCore.Formation(own.infantry,own.lancer,own.marksman),
            BattleBearCore.Formation(enemy.infantry,enemy.lancer,enemy.marksman))
    }
    static func labRank(_ enemy:Formation) -> [Formation] {
        BattleCalculator().rankAgainst(BattleBearCore.Formation(enemy.infantry,enemy.lancer,enemy.marksman)).map {
            Formation($0.formation.infantry,$0.formation.lancer,$0.formation.marksman)
        }
    }
    static func opponentProfiles(_ history:[BattleRecord]) -> [String] {
        let rows=history.sorted { $0.timestamp < $1.timestamp }.compactMap { report -> OpponentIntelligence.Battle? in
            guard let record=record(report) else { return nil }
            return .init(record:record,sessionId:report.sessionID)
        }
        return OpponentIntelligence.profiles(rows)
    }
    /// Production uses v5/v6 advisor; BearTacticalAI is NOT consulted.
    /// Execute outside the main thread. The legacy heuristic is retained only for regression history; active Ratio Lab uses v156.
    static func recommend(for anchor: BattleRecord, history: [BattleRecord]) -> Recommendation {
        guard anchor.validated else { return Recommendation(source:"NONE",confidence:"LOW",note:"Complete: "+anchor.missing.joined(separator:", ")) }
        let verdict=review(anchor)
        guard verdict.decision == .accept, let r=record(anchor) else {
            return Recommendation(source:"RESCAN",confidence:"LOW",note:"Numeric evidence needs review: "+verdict.reasons.joined(separator:", "))
        }
        let previous=earlier(anchor,history:history)
        let result=BattleBearCore.FormationAdvisor.advise(r,history:previous)
        guard result.nominal.source != "NONE", let baseline=result.nominal.baselineScore, let proposed=result.nominal.proposedScore else {
            return Recommendation(source:"NONE",confidence:"LOW",note:"Count/stat model unavailable.")
        }
        let sensitive=result.sensitivity?.sensitive ?? true
        let selection=sensitive ? r.own : result.decision.formation
        let status=sensitive ? "INPUT_SENSITIVE" : result.decision.status
        let source=sensitive ? "REVIEW" : status=="OBSERVED_BETTER" ? status : "MODEL_ESTIMATE"
        let formation=Formation(selection.infantry,selection.lancer,selection.marksman)
        let objective=r.role=="ATTACK" ? "enemy removals" : "own survivors"
        var note=String(format:"Current modeled %@ %.2f%%; nominal candidate %.2f%%. %@",objective,baseline*100,proposed*100,status)
        if sensitive { note += " Keep the current ratio until input evidence is reliable." }
        note += " Equal reference troop bases; skills/tier effects not separately modeled. Not a win probability."
        let count=previous.filter { BattleBearCore.FormationAdvisor.similarity(r,$0)>0 }.count
        return Recommendation(formation:formation,source:source,confidence:sensitive ? "LOW" : "MODEL",note:note,comparableCount:count)
    }
}

/// Single archive owner in the foreground app. ReplayKit only saves observations to
/// SharedStore; the app imports them when it next refreshes, avoiding two writers.
actor NativeIntelligenceService {
    private let integration: BearIntegration
    init(directory: URL) throws {
        let core=try BearCore(archiveURL:directory.appendingPathComponent("bear-intelligence-v6.json"))
        integration=BearIntegration(core:core)
    }
    func archive(_ history:[BattleRecord]) async throws {
        try await integration.start(history:history.map(NativeAnalysis.observation))
    }
    func diagnostics(_ history:[BattleRecord]) async throws -> String {
        try await integration.diagnostics(history:history.map(NativeAnalysis.observation))
    }
    func diagnostics(for report:BattleRecord, history:[BattleRecord]) async throws -> String {
        try await archive(history)
        let core=integration.core
        guard let analysis=await core.analyze(NativeAnalysis.observation(report)) else { return "Shadow analysis unavailable: complete or rescan the report." }
        func ratio(_ candidate: BearTacticalAI.Candidate?) -> String { candidate?.formation.parts.map(String.init).joined(separator:"/") ?? "Unavailable" }
        return """
        Mode: shadow only
        Earlier training examples: \(analysis.trainingExamples)
        Formations evaluated: \(analysis.ranking.candidates.count)
        Baseline: \(ratio(analysis.ranking.baselineBest))
        AI challenger: \(ratio(analysis.ranking.shadowBest))

        Production recommendations unchanged by AI.
        """
    }
}
