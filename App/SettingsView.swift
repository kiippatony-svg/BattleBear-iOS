import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: AppStore
    @State private var diagnostics: String?
    @State private var diagnosing = false
    private var bearArt: String { "battle_bear_" + (store.state.bear == "auto" ? (store.state.mode == .svs ? "svs" : "analyzer") : store.state.bear) }
    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Image("bb_settings_approved_header").resizable().scaledToFit().accessibilityHidden(true)
                ArtStage(image: "settings_bears", width: 684, height: 439) {
                    selection("svs", label: "SVS Bear").at(26,98,298,238)
                    selection("analyzer", label: "Analyzer Bear").at(357,98,298,238)
                    selection("auto", label: "Automatic bear style").at(20,346,644,76)
                }
                ArtStage(image: "settings_sizes", width: 750, height: 455) {
                    Text("IN-APP BEAR").font(.system(size: 26,weight: .bold)).frame(width: 370, height: 54).background(bearInk).at(75,78,370,54)
                    Text("ON").font(.system(size: 27,weight: .bold)).foregroundStyle(.cyan).frame(maxWidth: .infinity,maxHeight: .infinity).background(bearInk).at(594,66,132,84)
                    ForEach(0..<3,id: \.self) { index in
                        let size = ["Small","Normal","Large"][index]
                        Button { store.state.bearSize = size; store.persist() } label: { RoundedRectangle(cornerRadius: 14).stroke(store.state.bearSize == size ? Color.orange : .clear,lineWidth: 5).contentShape(Rectangle()) }
                            .accessibilityLabel(size + " bear").at([45,265,495][index],195,210,120)
                    }
                    Text("\(Int(store.state.opacity*100))%").font(.system(size: 28,weight: .bold)).frame(maxWidth: .infinity,maxHeight: .infinity).background(bearInk).at(620,334,86,58)
                    bearInk.at(62,338,555,75)
                    Slider(value: $store.state.opacity,in: 0.25...1).tint(.cyan).at(70,348,530,55).accessibilityLabel("Bear opacity")
                }
                Image(bearArt).resizable().scaledToFit().frame(height: store.state.bearSize == "Small" ? 65 : store.state.bearSize == "Normal" ? 95 : 125).opacity(store.state.opacity)
                Text("These controls set the bear shown inside Battle Bear on iOS.").font(.caption).foregroundStyle(.secondary)
                Picker("Result display", selection: Binding(get: { store.state.resultSeconds ?? 6 }, set: { store.state.resultSeconds = $0; store.persist() })) {
                    Text("3 seconds").tag(3); Text("6 seconds").tag(6); Text("10 seconds").tag(10)
                }.bearPanel()
                Text("Result timing applies inside Battle Bear. iOS controls notification banner duration.").font(.caption)
                Picker("Scanner skin", selection: Binding(get: { store.state.popupSkin ?? "bear" }, set: { store.state.popupSkin = $0; store.persist() })) {
                    Text("Battle Bear").tag("bear")
                    ForEach(store.state.ownedPopupSkins ?? [], id: \.self) { Text($0 == "tuna_head" ? "Tuna Queen" : "Halloween Pumpkin").tag($0) }
                }.bearPanel()
                Toggle("Background music", isOn: $store.state.music).bearPanel()
                Button { Task { await store.requestNotifications() } } label: { MetalLabel(text: "ENABLE NOTIFICATIONS") }
                Button {
                    diagnosing=true
                    Task { diagnostics=await store.intelligenceDiagnostics(); diagnosing=false }
                } label: { MetalLabel(text: diagnosing ? "ANALYZING…" : "BEAR INTELLIGENCE") }
                .disabled(diagnosing)
                if let diagnostics { Text(diagnostics).font(.caption.monospacedDigit()).textSelection(.enabled).bearPanel() }
                Text("Battle Bear iOS 0.3.0 • Core v7\nAndroid v0.9.21.156 calculation reference").font(.caption).foregroundStyle(.secondary)
            }.padding(.horizontal,10).padding(.bottom,30)
        }.background(bearInk).navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
            .onChange(of: store.state.opacity) { _,_ in store.persist() }
            .onChange(of: store.state.music) { _,_ in store.persist(); store.playMusic(active: true) }
    }
    private func selection(_ style: String, label: String) -> some View {
        Button { store.state.bear = style; store.persist() } label: { RoundedRectangle(cornerRadius: 14).stroke(store.state.bear == style ? Color.orange : .clear,lineWidth: 5).contentShape(Rectangle()) }.accessibilityLabel(label)
    }
}
