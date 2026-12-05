import SwiftUI
import PhotosUI
import ReplayKit

enum Route: Hashable {
    case heroLibrary, tuna, capture, armory, history, lab, settings, room(BearRoom), report(String), compare, learned, patterns, heroes, planner(Bool)
}

struct RootView: View {
    @EnvironmentObject var store: AppStore
    @State private var path: [Route] = []
    private let timer = Timer.publish(every: 3, on: .main, in: .common).autoconnect()
    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                ArtStage(image: "home", width: 941, height: 1672) {
                    homeLink("START LIVE ANALYSIS", .capture, 43,842,857,145)
                    Button { store.setMode(.svs); path.append(.capture) } label: { Color.clear.contentShape(Rectangle()) }
                        .accessibilityLabel("SVS Mode").at(38,1060,427,174)
                    homeLink("LIVE BATTLE", .capture, 480,1060,428,174)
                    homeLink("BATTLE HISTORY", .history, 38,1239,427,175)
                    homeLink("RATIO LAB", .lab, 480,1239,428,175)
                    homeLink("BEAR ARMORY", .armory, 38,1418,427,180)
                    homeLink("SETTINGS", .settings, 480,1418,428,180)
                    Text(store.status).font(.system(size: 22, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.65)
                        .foregroundStyle(.white).frame(width: 720, height: 48)
                        .background(bearInk).at(110, 990, 720, 48)
                }.padding(.bottom, 12)
            }.background(bearInk).toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Route.self) { route in destination(route).toolbar(.visible, for: .navigationBar) }
        }.tint(.cyan)
            .alert("Battle Bear", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
                Button("OK") { store.error = nil }
            } message: { Text(store.error ?? "") }
            .onReceive(timer) { _ in store.refresh() }
            .onChange(of: store.liveActive) { _, active in store.playMusic(active: !active) }
            .onChange(of: store.importing) { _, active in store.playMusic(active: !active) }
            .onChange(of: store.openReportTimestamp) { _, value in
                if let value { path.append(.report(value)); store.openReportTimestamp = nil }
            }
    }
    private func homeLink(_ label: String, _ route: Route, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> some View {
        Button { path.append(route) } label: { Color.clear.contentShape(Rectangle()) }.accessibilityLabel(label).at(x,y,w,h)
    }
    @ViewBuilder private func destination(_ route: Route) -> some View {
        switch route {
        case .heroLibrary: HeroLibraryView()
        case .tuna: TunaRoomView()
        case .capture: CaptureView()
        case .armory: ArmoryView()
        case .history: HistoryView()
        case .lab: RatioLabView()
        case .settings: SettingsView()
        case .room(let room): BearRoomView(room: room)
        case .report(let time): ReportView(timestamp: time)
        case .compare: CompareView()
        case .learned: LearningView()
        case .patterns: PatternsView()
        case .heroes: HeroLabView()
        case .planner(let foundry): PlannerView(foundry: foundry)
        }
    }
}

struct CaptureView: View {
    @EnvironmentObject var store: AppStore
    @State private var images: [PhotosPickerItem] = []
    @State private var side = BattleRole.unknown
    var body: some View {
        let importLabel = store.importing ? "READING…" : "SELECT SCREENSHOTS"
        RoomPage(art: store.state.mode == .city ? "bb_room_brawler" : "bb_room_svs") {
            Image(store.state.popupSkin.flatMap { ["tuna_head","pumpkin_head"].contains($0) ? $0 : nil } ?? ("battle_bear_" + (store.state.bear == "auto" ? (store.state.mode == .svs ? "svs" : "analyzer") : store.state.bear)))
                .resizable().scaledToFit().frame(height: store.state.bearSize == "Small" ? 65 : store.state.bearSize == "Normal" ? 95 : 125).opacity(store.state.opacity).accessibilityHidden(true)
            Text(store.status).font(.headline).bearPanel()
            Picker("Battle mode", selection: Binding(get: { store.state.mode }, set: { store.setMode($0) })) {
                ForEach(BattleMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented).disabled(store.liveActive || store.importing)
            if store.state.mode == .svs {
                Text("SVS session: \(store.state.sessionID?.prefix(8) ?? "—") • \(store.battles.filter { $0.sessionID == store.state.sessionID }.count) battles").font(.caption)
                Button { store.newSession() } label: { MetalLabel(text: "START NEW SVS SESSION") }.disabled(store.liveActive || store.importing)
            }
            if store.state.mode == .city { Text("1 vs 1 is active. Reports captured in this mode appear in Brawler Bear and general History.").bearPanel(.orange) }
            VStack(alignment: .leading, spacing: 12) {
                Text("IMPORT REPORT SCREENSHOTS").font(.headline)
                Text("Select one report's screenshots in top-to-bottom order. Include both overviews, troop counts, and all 24 stat values. Hero and expert pages are not required.")
                Picker("Your side", selection: $side) {
                    Text("Auto").tag(BattleRole.unknown); Text("Attack").tag(BattleRole.attack); Text("Defense").tag(BattleRole.defense)
                }.pickerStyle(.segmented)
                Text("Use a side override only when automatic detection is wrong. It applies to this import.").font(.caption).foregroundStyle(.secondary)
                PhotosPicker(selection: $images, maxSelectionCount: 15, selectionBehavior: .ordered, matching: .images) { MetalLabel(text: importLabel) }
                    .disabled(store.importing || store.liveActive)
            }.bearPanel()
            VStack(alignment: .leading, spacing: 12) {
                Text("LIVE REPORT READING • DEVICE TEST REQUIRED").font(.headline)
                Text("Start the screen broadcast, open WOS and scroll a report from the top. Stop from the iPhone's recording indicator. Return here to review the saved result.")
                if store.sharedAvailable {
                    BroadcastPicker().frame(width: 64, height: 64)
                        .background(Color.black.opacity(0.85), in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.cyan, lineWidth: 1))
                        .frame(maxWidth: .infinity)
                } else { Text("Live capture needs the signed app and its shared storage configuration. Screenshot import is available.").foregroundStyle(.orange) }
                Button("Enable result notifications") { Task { await store.requestNotifications() } }
                Text("The floating Android bear is not included over other apps. Results appear here and, when permitted, as iOS notifications.").font(.caption).foregroundStyle(.secondary)
            }.bearPanel()
            NavigationLink(value: Route.history) { MetalLabel(text: "OPEN BATTLE HISTORY") }
        }.navigationTitle("Live Analysis").navigationBarTitleDisplayMode(.inline)
            .onChange(of: images) { _, items in guard !items.isEmpty else { return }; Task { await store.importReports(items, role: side); images = [] } }
    }
}

struct BroadcastPicker: UIViewRepresentable {
    func makeUIView(context: Context) -> RPSystemBroadcastPickerView {
        let view = RPSystemBroadcastPickerView(frame: CGRect(x: 0,y: 0,width: 64,height: 64))
        view.preferredExtension = (Bundle.main.bundleIdentifier ?? "com.battlebear.ios") + ".broadcast"
        view.showsMicrophoneButton = false; view.tintColor = .white
        return view
    }
    func updateUIView(_ uiView: RPSystemBroadcastPickerView, context: Context) {}
}

struct ArmoryView: View {
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                NavigationLink(value: Route.tuna) { MetalLabel(text: "TUNA’S WONDERS") }
                ForEach(BearRoom.allCases) { room in
                    NavigationLink(value: Route.room(room)) {
                        VStack(alignment: .leading, spacing: 0) {
                            GeometryReader { geo in Image(room.artwork).resizable().scaledToFill().frame(width: geo.size.width,height: 190,alignment: .top).clipped() }.frame(height: 190)
                            VStack(alignment: .leading, spacing: 4) { Text(room.title).font(.title3.bold()); Text(room.purpose).font(.subheadline) }.padding(14)
                        }.background(bearInk).clipShape(RoundedRectangle(cornerRadius: 10)).overlay(RoundedRectangle(cornerRadius: 10).stroke(.cyan.opacity(0.5)))
                    }.buttonStyle(.plain)
                }
            }.padding()
        }.background(bearInk).navigationTitle("Bear Armory").navigationBarTitleDisplayMode(.inline)
    }
}

struct BearRoomView: View {
    @EnvironmentObject var store: AppStore
    let room: BearRoom
    var body: some View {
        RoomPage(art: room.artwork) {
            switch room {
            case .science:
                NavigationLink(value: Route.heroLibrary) { MetalLabel(text: "HERO LIBRARY") }
                NavigationLink(value: Route.heroes) { MetalLabel(text: "HERO FORMATION LAB") }
                NavigationLink(value: Route.lab) { MetalLabel(text: "RATIO LAB") }
            case .history:
                NavigationLink(value: Route.history) { MetalLabel(text: "OPEN BATTLE HISTORY") }
            case .svs:
                NavigationLink(value: Route.planner(false)) { MetalLabel(text: "CASTLE PLAN & PET BUFFS") }
            case .foundry:
                NavigationLink(value: Route.planner(true)) { MetalLabel(text: "FOUNDRY PLANNER") }
            case .maniac:
                NavigationLink(value: Route.compare) { MetalLabel(text: "COMPARE TWO BATTLES") }
                NavigationLink(value: Route.learned) { MetalLabel(text: "WHAT DID WE LEARN?") }
                NavigationLink(value: Route.patterns) { MetalLabel(text: "OPPONENT PATTERNS") }
            case .attack, .defense, .brawler:
                Text("Select a captured report to review the observations, recommendation evidence and next test.").bearPanel()
                if matching.isEmpty { Text("No matching captured reports yet.").foregroundStyle(.secondary) }
                ForEach(matching) { report in NavigationLink(value: Route.report(report.timestamp)) { BattleCard(report: report) }.buttonStyle(.plain) }
            }
        }.navigationBarTitleDisplayMode(.inline)
    }
    private var matching: [BattleRecord] {
        store.battles.filter { room == .brawler ? $0.mode == .city : $0.role == (room == .attack ? .attack : .defense) }
    }
}
