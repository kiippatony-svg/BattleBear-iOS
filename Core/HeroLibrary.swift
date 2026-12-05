import Foundation

struct HeroLibrary: Decodable {
    var heroes: [LibraryHero]
    static func load() throws -> HeroLibrary {
        guard let url = Bundle.main.url(forResource: "hero-library", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        return try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
    }
}
struct LibrarySkill: Decodable, Identifiable {
    var name: String; var effect: String; var icon: String?
    var id: String { name }
}
struct LibraryWidget: Decodable {
    var name: String; var icon: String; var stats: [String: [String: Double]]; var skills: [LibrarySkill]
}
struct LibraryHero: Decodable, Identifiable {
    var id: String; var name: String; var generation: Int; var rarity: String; var troop: String; var icon: String
    var stats: [String: [String: Double]]
    var exploration: [LibrarySkill]; var expedition: [LibrarySkill]; var special: [LibrarySkill]
    var widget: LibraryWidget?; var source: String; var checked: String
    func stat(_ mode: String, _ key: String, widget included: Bool) -> Double? {
        let base = stats[mode]?[key], extra = widget?.stats[mode]?[key]
        if included && (base != nil || extra != nil) { return (base ?? 0) + (extra ?? 0) }
        return base
    }
    var ratings: [(String, Int, String)] {
        let text = widget?.skills.last?.effect.lowercased() ?? ""
        let rally = text.contains("rall")
        let defense = ["defender","defense troops","defending","garrison"].contains { text.contains($0) }
        let first = expedition.first
        let effect = first?.effect.lowercased() ?? ""
        let utility = ["stamina","march speed","training speed","research speed"].contains { effect.contains($0) }
        let conditional = effect.contains("chance") || effect.contains("every")
        let broad = ["all troops","all troop","all enemy","troops' attack","troop attack","troops’ attack"].contains { effect.contains($0) }
        let evidence = widget?.skills.last.map { "Widget: \($0.name). \($0.effect)" } ?? "No exclusive widget. Review expedition skills."
        return [
            ("Rally leader", rally ? 5 : rarity == "Epic" ? 2 : 3, (rally ? "Explicit rally synergy. " : "No explicit rally widget synergy established. ") + evidence),
            ("Garrison", defense ? 5 : rarity == "Epic" ? 2 : 3, (defense ? "Explicit defending-troop synergy. " : "No explicit defensive widget synergy established. ") + evidence),
            ("Rally joiner", utility ? 1 : conditional ? 3 : broad ? 5 : 3, "First expedition skill only: \(first?.name ?? "Unknown"). \(first?.effect ?? "Not recorded")")
        ]
    }
}
