import SwiftUI

let bearInk = Color(red: 0.025, green: 0.07, blue: 0.11)

struct ArtStage<Content: View>: View {
    let image: String
    let width: CGFloat
    let height: CGFloat
    @ViewBuilder var content: () -> Content
    var body: some View {
        Color.clear
            .aspectRatio(width / height, contentMode: .fit)
            .overlay {
                GeometryReader { geometry in
                    let scale = min(geometry.size.width / width, geometry.size.height / height)
                    ZStack(alignment: .topLeading) {
                        Image(image).resizable().frame(width: width, height: height).accessibilityHidden(true)
                        content()
                    }
                    .frame(width: width, height: height, alignment: .topLeading)
                    .scaleEffect(scale, anchor: .topLeading)
                    .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
                }
            }
            .clipped()
    }
}

extension View {
    func at(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> some View {
        frame(width: w, height: h).position(x: x + w / 2, y: y + h / 2)
    }
    func bearPanel(_ accent: Color = .cyan) -> some View {
        padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(bearInk.opacity(0.96), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(accent.opacity(0.6), lineWidth: 1))
    }
}

struct MetalLabel: View {
    var text: String
    var body: some View {
        Text(text).font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
            .padding(.leading, 34).padding(.trailing, 12).frame(maxWidth: .infinity).frame(height: 48)
            .background(Image("metal_button").resizable()).contentShape(Rectangle())
    }
}

struct RoomPage<Content: View>: View {
    var art: String
    @ViewBuilder var content: () -> Content
    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Color.clear.aspectRatio(1.25, contentMode: .fit).accessibilityHidden(true)
                VStack(spacing: 14) { content() }.padding(.horizontal, 16).padding(.bottom, 36)
            }.background(alignment: .top) { Image(art).resizable().scaledToFit().accessibilityHidden(true) }
        }.background(bearInk).toolbarBackground(bearInk, for: .navigationBar)
    }
}

enum BearRoom: String, CaseIterable, Identifiable {
    case science, history, attack, defense, svs, foundry, brawler, maniac
    var id: String { rawValue }
    var title: String { rawValue.capitalized + " Bear" }
    var artwork: String { "bb_room_" + rawValue }
    var purpose: String {
        switch self {
        case .science: return "Hero trio & rally joiners"
        case .history: return "Your battle archive"
        case .attack: return "Review attacks & plan the next test"
        case .defense: return "Review defenses & garrisons"
        case .svs: return "Castle assignments & pet buffs"
        case .foundry: return "Foundry building assignments"
        case .brawler: return "1 vs 1 city battles"
        case .maniac: return "Compare battles & learn from evidence"
        }
    }
}
