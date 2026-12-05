import SwiftUI

struct HeroLibraryView: View {
    @EnvironmentObject var store: AppStore
    @State private var heroes: [LibraryHero] = []
    @State private var generation = 0
    @State private var troop = "All"
    @State private var search = ""
    @State private var selected: [String] = []
    @State private var comparing = false
    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Image("hero_library_header").resizable().scaledToFit()
                Text("Level 80 • 5 stars • Max skills • Widgets level 10\nChief, gear and pet bonuses excluded.").font(.caption)
                TextField("Search heroes", text: $search).textFieldStyle(.roundedBorder)
                Picker("Generation", selection: $generation) {
                    Text("All generations").tag(0)
                    ForEach(1...17, id: \.self) { Text("Gen \($0)").tag($0) }
                }
                Picker("Troop", selection: $troop) {
                    ForEach(["All","Infantry","Lancer","Marksman"], id: \.self) { Text($0).tag($0) }
                }.pickerStyle(.segmented)
                HStack {
                    Button("Compare \(selected.count)/3") { comparing = true }.disabled(selected.count < 2)
                    Spacer()
                    Button("Save selection") { do { try store.storage?.write(selected, named: "hero-library-selection.json") } catch { store.error = error.localizedDescription } }
                    Button("Load") { do { selected = (try store.storage?.load([String].self, named: "hero-library-selection.json") ?? []).filter { id in heroes.contains { $0.id == id } }.prefix(3).map { $0 } } catch { store.error = error.localizedDescription } }
                }.font(.caption)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3)) {
                    ForEach(filtered) { hero in
                        VStack {
                            NavigationLink { HeroDetailView(hero: hero) } label: {
                                VStack {
                                    Image("hero_" + hero.id).resizable().scaledToFit().frame(height: 95)
                                    Text(hero.name).font(.caption.bold())
                                    Text("Gen \(hero.generation) • \(hero.troop)").font(.system(size: 10))
                                }
                            }.buttonStyle(.plain)
                            Button(selected.contains(hero.id) ? "Selected ✓" : "Compare +") {
                                if selected.contains(hero.id) { selected.removeAll { $0 == hero.id } }
                                else if selected.count < 3 { selected.append(hero.id) }
                            }.font(.caption2).disabled(!selected.contains(hero.id) && selected.count == 3)
                        }.padding(6).background(Color(red: 0.03,green: 0.12,blue: 0.22)).overlay(RoundedRectangle(cornerRadius: 8).stroke(.yellow.opacity(0.6)))
                    }
                }
            }.padding()
        }.background(bearInk).navigationTitle("Hero Library")
            .task { do { heroes = try HeroLibrary.load().heroes } catch { store.error = error.localizedDescription } }
            .sheet(isPresented: $comparing) { NavigationStack { HeroComparisonView(heroes: selected.compactMap { id in heroes.first { $0.id == id } }).toolbar { Button("Done") { comparing = false } } } }
    }
    private var filtered: [LibraryHero] { heroes.filter { (generation == 0 || $0.generation == generation) && (troop == "All" || $0.troop == troop) && (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search)) } }
}
struct HeroDetailView: View {
    let hero: LibraryHero
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Image("hero_" + hero.id).resizable().scaledToFit().frame(height: 170).frame(maxWidth: .infinity)
                Text("\(hero.rarity) • Gen \(hero.generation) • \(hero.troop)")
                Text("Battle Bear role-fit assessments — not official ranks or predicted battle results.").font(.caption)
                ForEach(hero.ratings, id: \.0) { rating in
                    VStack(alignment: .leading) { Text("\(rating.0): \(rating.1)/5").bold(); Text(rating.2).font(.caption) }.bearPanel()
                }
                ForEach(["Exploration","Expedition"], id: \.self) { mode in
                    Text(mode + " base stats").font(.headline)
                    ForEach((hero.stats[mode] ?? [:]).keys.sorted(), id: \.self) { key in
                        Text("\(key): \(hero.stats[mode]?[key] ?? 0, specifier: "%.2f")\(mode == "Expedition" ? "%" : "")")
                    }
                }
                skills("Exploration skills", hero.exploration)
                skills("Expedition skills", hero.expedition)
                skills("Global hero skills", hero.special)
                if let widget = hero.widget {
                    Text("\(widget.name) • Widget level 10").font(.headline)
                    icon(widget.icon)
                    ForEach(widget.stats.keys.sorted(), id: \.self) { mode in
                        ForEach((widget.stats[mode] ?? [:]).keys.sorted(), id: \.self) { key in
                            Text("\(mode) \(key): +\(widget.stats[mode]?[key] ?? 0, specifier: "%.2f")\(mode == "Expedition" ? "%" : "")")
                        }
                    }
                    skills("Widget skills", widget.skills)
                }
                if let url = URL(string: hero.source) { Link("Official Wiki source • snapshot \(hero.checked)", destination: url) }
            }.padding()
        }.background(bearInk).navigationTitle(hero.name)
    }
    @ViewBuilder private func icon(_ name: String) -> some View {
        let key = "hero_asset_" + (name as NSString).deletingPathExtension
        if UIImage(named: key) != nil { Image(key).resizable().scaledToFit().frame(width: 55,height: 55) }
    }
    private func skills(_ title: String, _ entries: [LibrarySkill]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if !entries.isEmpty { Text(title).font(.headline) }
            ForEach(entries) { skill in HStack(alignment: .top) {
                if let image = skill.icon { icon(image) }
                VStack(alignment: .leading) { Text(skill.name).bold(); Text(skill.effect).font(.subheadline) }
            }.bearPanel() }
        }
    }
}
struct HeroComparisonView: View {
    let heroes: [LibraryHero]
    @State private var widgets = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Toggle("Include additional widget stats", isOn: $widgets)
                Text("Differences from the first hero. Expedition differences are percentage points. Skill effects are not added to these stats.").font(.caption)
                ForEach(["Exploration","Expedition"], id: \.self) { mode in
                    Text(mode).font(.title3)
                    ForEach(keys(mode), id: \.self) { key in
                        VStack(alignment: .leading) {
                            Text(key).bold()
                            ForEach(heroes) { hero in
                                if let value = hero.stat(mode,key,widget: widgets) {
                                    HStack {
                                        Text(hero.name); Spacer(); Text(String(format: "%.2f%@",value,mode == "Expedition" ? "%" : ""))
                                        if let base = heroes.first?.stat(mode,key,widget: widgets) { Text(String(format: "%+.2f%@",value-base,mode == "Expedition" ? " pp" : "")).foregroundStyle(.secondary) }
                                    }.font(.caption)
                                } else { Text("\(hero.name): —").font(.caption) }
                            }
                        }.bearPanel()
                    }
                }
            }.padding()
        }.background(bearInk).navigationTitle("Compare heroes")
    }
    private func keys(_ mode: String) -> [String] {
        Array(Set(heroes.flatMap { hero in Array((hero.stats[mode] ?? [:]).keys) + (widgets ? Array((hero.widget?.stats[mode] ?? [:]).keys) : []) })).sorted()
    }
}
