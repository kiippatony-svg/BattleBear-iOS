import SwiftUI
import UserNotifications

struct RatioLabView: View {
    @EnvironmentObject var store: AppStore
    @State private var enemy = ["10", "40", "50"]
    @State private var own = ["40", "20", "40"]
    @State private var result = ""
    @State private var showingResult = false
    @State private var saving = false
    var body: some View {
        ScrollView {
            ArtStage(image: "bb_ratio_approved_shell", width: 684, height: 1412) {
                ForEach(0..<3, id: \.self) { index in
                    ratioField($enemy[index], label: "Enemy \(["Infantry","Lancer","Marksman"][index])").at(423,[299,367,437][index],214,58)
                    ratioField($own[index], label: "Your \(["Infantry","Lancer","Marksman"][index])").at(423,[648,719,789][index],214,58)
                    Button { if let f = Formation(text: store.state.savedRatios[index]) { own = f.values.map(String.init) } } label: {
                        Text(store.state.savedRatios[index].isEmpty ? "+ \(index+1) EMPTY" : store.state.savedRatios[index]).font(.system(size: 22,weight: .bold)).frame(maxWidth: .infinity,maxHeight: .infinity).background(bearInk)
                    }.at([42,254,465][index],1006,178,48)
                }
                total(enemy, label: "Enemy").at(116,516,520,38)
                total(own, label: "Your").at(116,866,520,38)
                Button { if formation(own) != nil { saving = true } else { invalid(own) } } label: { Color.clear.contentShape(Rectangle()) }.at(36,1068,612,66).accessibilityLabel("Save current formation")
                Button { search() } label: { Color.clear.contentShape(Rectangle()) }.at(29,1148,626,84).accessibilityLabel("Search 188 formations")
                NavigationLink(value: Route.learned) { Color.clear.contentShape(Rectangle()) }.at(30,1245,620,150).accessibilityLabel("Battle learning")
            }
        }.background(bearInk).navigationTitle("Ratio Lab").navigationBarTitleDisplayMode(.inline)
            .confirmationDialog("Save test formation", isPresented: $saving) {
                ForEach(0..<3,id: \.self) { index in Button("Slot \(index+1)") { store.state.savedRatios[index] = formation(own)?.text ?? ""; store.persist() } }
            }
            .sheet(isPresented: $showingResult) { NavigationStack { ScrollView { Text(result).frame(maxWidth: .infinity,alignment: .leading).padding() }.navigationTitle("Ratio Lab Result").toolbar { Button("Done") { showingResult = false } } }.presentationDetents([.medium,.large]) }
    }
    private func ratioField(_ value: Binding<String>, label: String) -> some View {
        TextField(label,text: value).keyboardType(.numberPad).multilineTextAlignment(.center).font(.system(size: 34,weight: .bold))
            .foregroundStyle(.white).background(bearInk).overlay(RoundedRectangle(cornerRadius: 8).stroke(.cyan)).accessibilityLabel(label)
    }
    private func total(_ values: [String], label: String) -> some View {
        let n = values.compactMap(Int.init).reduce(0,+)
        return Text("TOTAL \(n)% • \(label) \(values.joined(separator: " / "))").font(.system(size: 22)).foregroundStyle(formation(values) != nil ? .green : .red).frame(maxWidth: .infinity,maxHeight: .infinity).background(bearInk)
    }
    private func formation(_ values: [String]) -> Formation? { Formation(text: values.joined(separator: "/")) }
    private func invalid(_ values: [String]) { result = "Enter all three nonnegative percentages totaling 100%. Current total: \(values.compactMap(Int.init).reduce(0,+))%."; showingResult = true }
    private func search() {
        guard let enemyRatio = formation(enemy) else { invalid(enemy); return }
        guard let ownRatio = formation(own) else { invalid(own); return }
        result = "Enemy \(enemyRatio.text)\nManual \(ownRatio.text) • score \(String(format: "%+.1f",NativeAnalysis.labScore(ownRatio,enemy:enemyRatio)))\n\nTOP PRACTICAL LAB CANDIDATES (\(BattleEngine.candidates.count) searched)\n"
        result += NativeAnalysis.labRank(enemyRatio).enumerated().map { "\($0.offset+1). \($0.element.text) • \(String(format: "%+.1f",NativeAnalysis.labScore($0.element,enemy:enemyRatio)))" }.joined(separator: "\n")
        result += "\n\nLAB candidates only. Scores are not win probabilities. Validated battle evidence remains the priority in SVS analysis."
        showingResult = true
    }
}

struct HeroLabView: View {
    @EnvironmentObject var store: AppStore
    @State private var generation = 13
    @State private var defense = false
    @State private var details: Hero?
    var body: some View {
        RoomPage(art: "bb_room_science") {
            Picker("Plan", selection: $defense) { Text("Attack Rally").tag(false); Text("Defense / Garrison").tag(true) }.pickerStyle(.segmented)
            Picker("Maximum generation", selection: $generation) { ForEach(1...17,id: \.self) { Text("Gen \($0)").tag($0) } }
            ForEach(0..<3,id: \.self) { index in
                VStack(alignment: .leading) {
                    Picker(["INFANTRY", "LANCER", "MARKSMAN"][index],selection: $store.state.heroSlots[index]) {
                        Text("Select hero").tag("")
                        ForEach(store.heroes.filter { $0.troop == ["INF","LAN","MM"][index] && ($0.generation <= generation || $0.name == store.state.heroSlots[index]) }) { hero in Text("\(hero.name) • Gen \(hero.generation)").tag(hero.name) }
                    }
                    if let hero = store.heroes.first(where: { $0.name == store.state.heroSlots[index] }) {
                        Text(defense ? hero.defense : hero.attack).font(.caption)
                        Button("Skill details") { details = hero }
                    }
                }.bearPanel()
            }
            Text("\(store.state.heroSlots.filter { !$0.isEmpty }.count)/3 leaders • \(store.state.joiners.count)/15 joining heroes").font(.headline)
            Text("Hero and widget bonuses depend on actual upgrades. Planning selections are not evidence of which heroes fought in an OCR report.").font(.caption).foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.flexible()),GridItem(.flexible())],spacing: 10) {
                ForEach(store.heroes.filter { $0.generation <= generation }) { hero in
                    Button {
                        if store.state.joiners.contains(hero.name) { store.state.joiners.removeAll { $0 == hero.name } }
                        else if store.state.joiners.count < 15 { store.state.joiners.append(hero.name) }
                    } label: { Text(hero.name).font(.subheadline).frame(maxWidth: .infinity,minHeight: 44).background(store.state.joiners.contains(hero.name) ? Color.orange.opacity(0.3) : bearInk).overlay(RoundedRectangle(cornerRadius: 6).stroke(store.state.joiners.contains(hero.name) ? .orange : .gray)) }
                        .contextMenu { Button("Buff / debuff details") { details = hero } }
                }
            }
            Button("Clear joining heroes") { store.state.joiners = [] }
            NavigationLink(value: Route.lab) { MetalLabel(text: "TEST TARGET RATIO") }
        }.navigationTitle("Hero Formation Lab").navigationBarTitleDisplayMode(.inline)
            .onChange(of: store.state.heroSlots) { _,_ in store.persist() }
            .onChange(of: store.state.joiners) { _,_ in store.persist() }
            .sheet(item: $details) { hero in NavigationStack { VStack(alignment: .leading,spacing: 16) { Text("Gen \(hero.generation) • \(hero.troop)"); Text("Attack: \(hero.attack)"); Text("Defense: \(hero.defense)"); Text("Joiner role: \(hero.joiner)"); Text(hero.details); Spacer() }.padding().navigationTitle(hero.name).toolbar { Button("Done") { details = nil } } }.presentationDetents([.medium,.large]) }
    }
}

struct PlanSite: Identifiable { let id: String; let name: String; let x: CGFloat; let y: CGFloat }

struct PlannerView: View {
    @EnvironmentObject var store: AppStore
    var foundry: Bool
    @State private var selected = ""
    @State private var editing = false
    @State private var fields = ["", "", "", ""]
    @State private var rallyTab = false
    @State private var editLeaders = false
    var sites: [PlanSite] { foundry ? [
        PlanSite(id:"boiler",name:"BOILER",x:318,y:461),PlanSite(id:"repair_iv",name:"REPAIR IV",x:624,y:465),PlanSite(id:"mercenary",name:"MERCENARY",x:473,y:568),PlanSite(id:"prototype_i",name:"PROTOTYPE I",x:211,y:663),PlanSite(id:"repair_i",name:"REPAIR I",x:125,y:792),PlanSite(id:"imperial",name:"IMPERIAL",x:476,y:754),PlanSite(id:"repair_ii",name:"REPAIR II",x:785,y:702),PlanSite(id:"prototype_ii",name:"PROTOTYPE II",x:756,y:849),PlanSite(id:"munition",name:"MUNITION",x:476,y:943),PlanSite(id:"repair_iii",name:"REPAIR III",x:334,y:1072),PlanSite(id:"transit",name:"TRANSIT",x:623,y:1071)
    ] : [PlanSite(id:"castle",name:"CASTLE",x:312,y:495),PlanSite(id:"north",name:"NORTH TURRET",x:308,y:356),PlanSite(id:"west",name:"WEST TURRET",x:111,y:520),PlanSite(id:"east",name:"EAST TURRET",x:505,y:520),PlanSite(id:"south",name:"SOUTH TURRET",x:310,y:700)] }
    var site: PlanSite { sites.first(where: { $0.id == selected }) ?? sites[0] }
    var roles: [String] { foundry ? ["HOLDER","RALLY LEAD","REINFORCEMENT","BACKUP"] : ["HOLDER","RALLY LEAD","BACKUP"] }
    private func key(_ role: String) -> String { "\(foundry ? "foundry" : "castle").\(site.id).\(role)" }
    var body: some View {
        ScrollView {
            if foundry { foundryMap }
            else {
                Picker("Planner", selection: $rallyTab) { Text("Castle Plan").tag(false); Text("Rally & Pet Buffs").tag(true) }.pickerStyle(.segmented).padding()
                if rallyTab { buffPlan.padding() } else { castleMap }
            }
            VStack(spacing: 12) {
                Text("Select building").font(.caption)
                Picker("Building", selection: $selected) { ForEach(sites) { Text($0.name).tag($0.id) } }.pickerStyle(.menu)
                Text("Plan notes").font(.headline)
                TextEditor(text: Binding(get: { store.state.plannerNotes[foundry ? "foundry" : "svs"] ?? "" },set: { store.state.plannerNotes[foundry ? "foundry" : "svs"] = $0; store.persist() })).frame(height: 100).bearPanel()
            }.padding()
        }.background(bearInk).navigationTitle(foundry ? "Foundry Planner" : "Castle Plan").navigationBarTitleDisplayMode(.inline)
            .onAppear { selected = sites[0].id }
            .sheet(isPresented: $editing) { editor }
            .sheet(isPresented: $editLeaders) {
                NavigationStack {
                    Form {
                        Section("One rally leader per line") { TextEditor(text: $store.state.leaders).frame(height: 180) }
                        Stepper("Duration \(store.state.buffMinutes) minutes",value: $store.state.buffMinutes,in: 1...1440)
                    }.navigationTitle("Rally Order").toolbar { Button("Done") { store.state.leaderIndex = 0; store.persist(); editLeaders = false } }
                }
            }
    }
    private var foundryMap: some View {
        ArtStage(image:"bb_foundry_planner",width:941,height:1672) {
            ForEach(sites) { site in Button { selected = site.id } label: { RoundedRectangle(cornerRadius: 10).stroke(selected == site.id ? Color.orange : .clear,lineWidth: 3).contentShape(Rectangle()) }.at(site.x-69,site.y-57,138,107).accessibilityLabel(site.name) }
            Color.clear.contentShape(Rectangle()).at(40,263,422,80)
            Button { beginEdit() } label: { Color.clear.contentShape(Rectangle()) }.at(479,263,423,80).accessibilityLabel("Building roles")
            VStack(alignment: .leading, spacing: 10) {
                Text(site.name).font(.system(size: 34,weight: .bold)).foregroundStyle(.orange)
                ForEach(roles,id: \.self) { role in HStack { Text(role); Spacer(); Text(store.state.assignments[key(role)].flatMap { $0.isEmpty ? nil : $0 } ?? "—") }.font(.system(size: 25)).lineLimit(1) }
            }.padding(22).frame(maxWidth: .infinity,maxHeight: .infinity).background(bearInk).at(49,1220,840,257)
            Button { beginEdit() } label: { Color.clear.contentShape(Rectangle()) }.at(73,1484,794,91).accessibilityLabel("Edit assignment")
        }
    }
    private var castleMap: some View {
        ArtStage(image:"castle_panel",width:616,height:1142) {
            ForEach(sites) { site in Button { selected = site.id } label: { RoundedRectangle(cornerRadius: 8).stroke(self.site.id == site.id ? Color.orange : .clear,lineWidth: 3).contentShape(Rectangle()) }.at(site.x-50,site.y-45,100,90).accessibilityLabel(site.name) }
            VStack(alignment: .leading, spacing: 12) {
                Text(site.name).font(.system(size: 24,weight: .bold)).foregroundStyle(.orange)
                ForEach(roles,id: \.self) { role in HStack { Text(role); Spacer(); Text(store.state.assignments[key(role)].flatMap { $0.isEmpty ? nil : $0 } ?? "—") }.font(.system(size: 20)).lineLimit(1) }
            }.padding(16).frame(maxWidth: .infinity,maxHeight: .infinity).background(bearInk).at(205,800,360,190)
            Button { beginEdit() } label: { Text("EDIT ASSIGNMENT").font(.system(size: 25,weight: .bold)).frame(maxWidth: .infinity,maxHeight: .infinity).background(Image("metal_button").resizable()) }.at(68,1012,485,88)
        }
    }
    private func beginEdit() { fields = roles.map { store.state.assignments[key($0)] ?? "" }; editing = true }
    private var editor: some View {
        NavigationStack {
            Form { Section(site.name) { ForEach(roles.indices,id: \.self) { i in TextField(roles[i],text: $fields[i]).textInputAutocapitalization(.words) } } }
                .navigationTitle("Building Roles")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { editing = false } }
                    ToolbarItem(placement: .confirmationAction) { Button("Save") { for (i,role) in roles.enumerated() { store.state.assignments[key(role)] = fields[i].trimmingCharacters(in: .whitespacesAndNewlines) }; store.persist(); editing = false } }
                }
        }
    }
    private var buffPlan: some View {
        VStack(alignment: .leading, spacing: 16) {
            ArtStage(image: "rally_panel", width: 614, height: 1142) {
                Text(store.state.buffEnds != nil ? "PET BUFFS ACTIVE" : store.currentLeader == nil ? "ADD RALLY LEADERS" : "READY TO START").font(.system(size: 23,weight: .bold)).background(bearInk).at(202,310,324,33)
                Text(store.currentLeader ?? "—").font(.system(size: 23,weight: .bold)).foregroundStyle(.orange).background(bearInk).at(207,355,199,31)
                Group {
                    if let ends = store.state.buffEnds { Text(ends,style: .timer) }
                    else { Text("—:—") }
                }.font(.system(size: 60,weight: .bold,design: .monospaced)).frame(maxWidth: .infinity,maxHeight: .infinity).background(bearInk).at(150,397,330,82)
                Text("NEXT: \(store.nextLeader ?? "—")").font(.system(size: 18,weight: .bold)).background(bearInk).at(213,523,260,23)
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(Array(store.leaders.enumerated()),id: \.offset) { index,leader in
                            HStack { Text("\(index+1)"); Text(leader); Spacer(); Text(index < store.state.leaderIndex ? "USED" : index == store.state.leaderIndex ? "READY" : "WAITING") }.font(.system(size: 21)).padding(8).background(bearInk)
                        }
                    }
                }.background(bearInk).at(51,630,495,165)
                Button { editLeaders = true } label: { Color.clear.contentShape(Rectangle()) }.at(512,576,60,50).accessibilityLabel("Edit rally order").disabled(store.state.buffEnds != nil)
                Button {
                    if store.leaders.isEmpty { editLeaders = true }
                    else if store.state.buffEnds != nil { store.advanceBuff() }
                    else if store.currentLeader == nil { store.resetBuff() }
                    else { Task { await store.requestNotifications(); store.startBuff() } }
                } label: { Text(store.state.buffEnds == nil ? "START PET BUFFS" : "BUFFS USED • NEXT LEADER").font(.system(size: 20,weight: .bold)).padding(.leading,65).frame(maxWidth: .infinity,maxHeight: .infinity).background(Image("metal_button").resizable()) }.at(40,807,540,72)
                Button { store.state.buffEnds = nil; store.persist(); UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["pet-buff"]) } label: { Text("STOP TIMER").font(.system(size: 20,weight: .bold)).background(bearInk) }.at(41,888,255,57)
                Button { store.resetBuff() } label: { Text("RESET ORDER").font(.system(size: 20,weight: .bold)).background(bearInk) }.at(314,888,260,57)
            }
            Button("Edit leaders and duration (\(store.state.buffMinutes) minutes)") { editLeaders = true }.disabled(store.state.buffEnds != nil)
            Text("The next leader waits for a new explicit buff start. The timer restores after reopening the app.").font(.caption).foregroundStyle(.secondary)
        }
    }
}
