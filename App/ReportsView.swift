import SwiftUI

struct BattleCard: View {
    let report: BattleRecord
    var body: some View {
        ArtStage(image: report.outcome == .victory ? "history_win" : "history_loss", width: 828, height: 198) {
            Text(report.outcome.rawValue.capitalized).font(.system(size: 42, weight: .bold)).foregroundStyle(report.outcome == .victory ? .green : .red).frame(maxWidth: .infinity,alignment: .leading).at(182,12,500,46)
            Text("\(report.role.rawValue) • \(report.timestamp)").font(.system(size: 25, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7).at(182,58,500,32)
            Text("Opponent: \(report.opponent.isEmpty ? "Unknown" : report.opponent)").font(.system(size: 23)).lineLimit(1).at(182,88,510,30)
            HStack {
                Text("OUR \(report.own.formation?.text ?? "—")").foregroundStyle(.cyan)
                Spacer(minLength: 8)
                Text("ENEMY \(report.enemy.formation?.text ?? "—")").foregroundStyle(.orange)
            }.font(.system(size: 23,weight: .bold)).padding(.horizontal,16).background(bearInk).at(48,120,732,52)
        }.accessibilityElement(children: .combine)
    }
}

struct HistoryView: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 8) {
                Image("bb_history_locked_header").resizable().scaledToFit().accessibilityHidden(true)
                if store.battles.isEmpty { Text("No complete battles yet. Import a report or start live analysis.").bearPanel().padding() }
                ForEach(store.battles) { report in NavigationLink(value: Route.report(report.timestamp)) { BattleCard(report: report) }.buttonStyle(.plain) }
                if store.records.contains(where: { !$0.validated }) {
                    Text("INCOMPLETE REPORTS").font(.headline).padding(.top)
                    ForEach(store.records.filter { !$0.validated }) { report in
                        NavigationLink(value: Route.report(report.timestamp)) {
                            VStack(alignment: .leading) { Text(report.timestamp); Text("Missing: \(report.missing.joined(separator: ", "))").font(.caption) }.bearPanel(.orange)
                        }.buttonStyle(.plain).padding(.horizontal)
                    }
                }
            }.padding(.bottom,30)
        }.background(bearInk).navigationTitle("Battle History").navigationBarTitleDisplayMode(.inline)
    }
}

struct ReportView: View {
    @EnvironmentObject var store: AppStore
    var timestamp: String
    @State private var recommendation: Recommendation?
    @State private var analyzedRequest: NativeReportRequest?
    @State private var shadowText: String?
    @State private var shadowLoading = false
    private var request: NativeReportRequest? {
        store.records.first(where: { $0.timestamp == timestamp }).map { NativeReportRequest(anchor:$0,history:store.battles) }
    }
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image("bb_details_approved_header").resizable().scaledToFit().accessibilityHidden(true)
                if let report = store.records.first(where: { $0.timestamp == timestamp }) {
                    content(report).padding(.horizontal)
                } else { Text("This report is not available.").bearPanel().padding() }
            }.padding(.bottom,32)
        }.background(bearInk).navigationTitle("Battle Details").navigationBarTitleDisplayMode(.inline)
            .task(id: request) {
                guard let current=request else { return }
                recommendation=nil; analyzedRequest=nil; shadowText=nil
                let result=await Task.detached(priority:.userInitiated) {
                    NativeAnalysis.recommend(for:current.anchor,history:current.history)
                }.value
                guard !Task.isCancelled else { return }
                recommendation=result; analyzedRequest=current
            }
    }
    @ViewBuilder private func content(_ report: BattleRecord) -> some View {
        let result = (analyzedRequest == request ? recommendation : nil) ?? Recommendation(source:"ANALYZING",confidence:"—",note:"Evaluating count/stat model…")
        Text("\(report.role.rawValue) • \(report.outcome.rawValue)\n\(report.timestamp)\n\(report.opponent.isEmpty ? "Opponent not captured" : report.opponent)").font(.headline).bearPanel(report.role == .attack ? .red : .cyan)
        if !report.validated { Text("Incomplete report. Missing: \(report.missing.joined(separator: ", ")). Reimport or rescan this report from the top to complete it.").bearPanel(.orange) }
        HStack(alignment: .top) {
            overview("OUR", report.own, .cyan)
            overview("ENEMY", report.enemy, .orange)
        }
        VStack(alignment: .leading, spacing: 10) {
            Text("OBSERVATIONS").font(.headline)
            if let a = report.own.injuryRate, let b = report.enemy.injuryRate { Text(String(format: "Own injured %.1f%% • Enemy injured %.1f%%", a, b)) }
            if let own = report.own.troops, let enemy = report.enemy.troops, own > 0 { Text(String(format: "Enemy troop count %.2f× ours",Double(enemy)/Double(own))) }
            let gaps = BattleRecord.statKeys.compactMap { key -> Double? in guard let a = report.own.stats[key], let b = report.enemy.stats[key] else { return nil }; return a-b }
            if !gaps.isEmpty { Text(String(format: "Captured average stat gap: %+.1f percentage points (%d/12 rows)",BattleEngine.average(gaps),gaps.count)) }
            Text("A win or defeat alone does not establish why it happened. Heroes, skills, troop tier and buffs are not fully captured.").font(.caption).foregroundStyle(.secondary)
        }.bearPanel()
        VStack(alignment: .leading, spacing: 10) {
            Text("\(result.headline) \(result.formation?.text ?? result.source)").font(.title3.bold())
            Text("Source: \(result.source) • \(result.confidence)").foregroundStyle(.orange)
            Text(result.note)
            Text("Other similar reports: \(store.battles.filter { $0.key != report.key && $0.role == report.role && ($0.enemy.formation?.distance(to: report.enemy.formation ?? Formation(-100,-100,-100)) ?? 999) <= 20 }.count)").font(.caption)
            if result.formation != nil { Text("NEXT TEST\nKeep heroes, buffs, troop tier and total troops close. Change one formation and compare the next report.") }
        }.bearPanel(.orange)
        DisclosureGroup("Full captured numbers") {
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 10) {
                GridRow { Text("STAT"); Text("OUR"); Text("ENEMY") }.font(.caption.bold())
                ForEach(BattleRecord.statKeys, id: \.self) { key in GridRow {
                    Text(key).font(.caption); Text(report.own.stats[key].map { String(format: "%.1f%%",$0) } ?? "—").font(.caption.monospacedDigit()); Text(report.enemy.stats[key].map { String(format: "%.1f%%",$0) } ?? "—").font(.caption.monospacedDigit())
                } }
            }.padding(.top)
        }.bearPanel()
        Text("Hero and expert scanning is not required. Count/stat analysis does not infer hero skills or troop tiers.").font(.subheadline).bearPanel()
        DisclosureGroup("Bear Intelligence • shadow only") {
            Button(shadowLoading ? "ANALYZING…" : "RUN SHADOW DIAGNOSTICS") {
                shadowLoading=true
                Task { shadowText=await store.intelligenceDiagnostics(report:report); shadowLoading=false }
            }.disabled(shadowLoading || !NativeAnalysis.eligible(report))
            if let shadowText { Text(shadowText).font(.caption.monospacedDigit()).textSelection(.enabled) }
        }.bearPanel()
        NavigationLink(value: Route.compare) { MetalLabel(text: "COMPARE TWO BATTLES") }
    }
    private func overview(_ title: String, _ side: BattleSide, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline).foregroundStyle(color)
            Text(side.formation?.text ?? "—").font(.headline.monospacedDigit()).minimumScaleFactor(0.7)
            ForEach([("Troops",side.troops),("Losses",side.losses),("Injured",side.injured),("Lightly injured",side.lightlyInjured),("Survivors",side.survivors)],id: \.0) { pair in
                VStack(alignment: .leading, spacing: 2) { Text(pair.0).font(.caption).foregroundStyle(.secondary); Text(pair.1.map { $0.formatted() } ?? "—").font(.subheadline.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6) }
            }
        }.bearPanel(color)
    }
}

struct CompareView: View {
    @EnvironmentObject var store: AppStore
    @State private var first = ""
    @State private var second = ""
    var body: some View {
        RoomPage(art: "bb_room_maniac") {
            choose("First report", selection: $first)
            choose("Second report", selection: $second)
            if let a = store.battles.first(where: { $0.id == first }), let b = store.battles.first(where: { $0.id == second }) {
                let result = BattleEngine.compare(a,b)
                VStack(alignment: .leading, spacing: 12) {
                    Text(result.valid ? "USEFUL COMPARISON" : "COMPARISON LIMITS").font(.headline)
                    ForEach(result.limits,id: \.self) { Text($0) }
                    Text("WHAT CHANGED").font(.headline); Text(result.change)
                    Text("VALID CONCLUSION").font(.headline); Text(result.conclusion)
                    Text("NEXT TEST").font(.headline); Text(result.nextTest)
                }.bearPanel(result.valid ? .green : .orange)
                DisclosureGroup("Open the underlying evidence") {
                    NavigationLink(value: Route.report(a.timestamp)) { Text("First full report") }.padding()
                    NavigationLink(value: Route.report(b.timestamp)) { Text("Second full report") }.padding()
                }.bearPanel()
            } else { Text("Choose two saved reports. Same opponent, same role and unchanged enemy formation give the most useful comparison.").bearPanel() }
        }.navigationTitle("Compare Battles").navigationBarTitleDisplayMode(.inline)
    }
    private func choose(_ title: String, selection: Binding<String>) -> some View {
        Picker(title, selection: selection) {
            Text("Choose a report").tag("")
            ForEach(store.battles) { report in Text("\(report.timestamp) • \(report.opponent) • \(report.role.rawValue)").tag(report.id) }
        }.pickerStyle(.menu).bearPanel()
    }
}

struct LearningView: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        RoomPage(art: "bb_room_maniac") {
            if groups.isEmpty { Text("No complete evidence yet. Capture battles to begin learning.").bearPanel() }
            ForEach(groups, id: \.key) { group in
                let rows = group.value
                let wins = rows.filter { $0.outcome == .victory }.count
                VStack(alignment: .leading, spacing: 10) {
                    Text(wins >= 3 && wins == rows.count ? "STRONG POSITIVE" : rows.count >= 3 && wins == 0 ? "REPEATED WARNING" : "EARLY SIGNAL").font(.headline).foregroundStyle(.orange)
                    Text(group.key).font(.headline)
                    Text("\(wins) W / \(rows.count-wins) L • \(rows.count) observed reports")
                    let confidence = BattleEngine.contextConfidence(rows)
                    Text("Confidence: \(confidence.label) • \(confidence.score)/100").font(.caption)
                    Text(String(format: "Average own injured: %.1f%%", BattleEngine.average(rows.compactMap { $0.own.injuryRate })))
                    if let best = rows.sorted(by: { a,b in a.outcome != b.outcome ? a.outcome == .victory : (a.own.injuryRate ?? 100) < (b.own.injuryRate ?? 100) }).first {
                        Text("Best observed: \(best.own.formation?.text ?? "—") • \(best.outcome.rawValue)")
                    }
                    Text(wins == 0 ? "No winning formation observed in this group. Do not call a losing ratio a proven counter." : "This group contains observed wins; test whether they repeat under comparable conditions.")
                    Text("NEXT TEST • Change one formation. DATA LIMITS • Stats, buffs and heroes may differ.").font(.caption).foregroundStyle(.secondary)
                }.bearPanel()
            }
        }.navigationTitle("What Did We Learn?").navigationBarTitleDisplayMode(.inline)
    }
    private var groups: [(key: String,value: [BattleRecord])] {
        BattleEngine.contextGroups(store.battles).compactMap { rows in
            guard let anchor = rows.first else { return nil }
            return (key: "\(anchor.role.rawValue) • Enemy ~\(anchor.enemy.formation?.text ?? "—") • \(anchor.timestamp)", value: rows)
        }
    }
}

struct PatternsView: View {
    @EnvironmentObject var store: AppStore
    private var groups: [(key: String,value: [BattleRecord])] { Dictionary(grouping: store.battles.filter { !$0.normalizedOpponent.isEmpty },by: { $0.normalizedOpponent+"|"+$0.role.rawValue }).sorted { $0.value.count > $1.value.count } }
    var body: some View {
        RoomPage(art: "bb_room_maniac") {
            if groups.isEmpty { Text("No named opponent history yet.").bearPanel() }
            ForEach(Array(NativeAnalysis.opponentProfiles(store.battles).enumerated()),id: \.offset) { item in
                Text(item.element).bearPanel()
            }
            ForEach(groups,id: \.key) { group in
                VStack(alignment: .leading, spacing: 10) {
                    Text("\(group.value.first?.opponent ?? "") • \(group.value.first?.role.rawValue ?? "")").font(.headline)
                    let wins = group.value.filter { $0.outcome == .victory }.count
                    Text("\(group.value.count) reports • \(wins) W / \(group.value.count-wins) L")
                    let ratios = Dictionary(grouping: group.value, by: { $0.enemy.formation?.text ?? "—" }).sorted { $0.value.count > $1.value.count }
                    ForEach(ratios,id: \.key) { ratio in
                        Text("Enemy \(ratio.key) • \(ratio.value.count) reports • \(ratio.value.filter { $0.outcome == .victory }.count) W")
                    }
                    Text("Observed tendencies describe past reports; they do not predict the next formation.").font(.caption).foregroundStyle(.secondary)
                }.bearPanel()
            }
        }.navigationTitle("Opponent Patterns").navigationBarTitleDisplayMode(.inline)
    }
}
