//
//  PresetsView.swift
//  Phost
//
//  Created by Lucca Pivoto on 14/07/25.
//
import SwiftUI

/// Capa pronta: um shader de `CoverShaders.metal` + as 3 cores que ele usa.
struct CoverPreset: Identifiable {
    let id: String        // salvo no catálogo (`coverPresetID`); não mude depois de publicado
    let name: String      // lido pelo VoiceOver
    let shader: String    // nome da função [[stitchable]] no .metal
    let colors: [Color]   // c1, c2, c3

    static let all: [CoverPreset] = [
        CoverPreset(id: "ink", name: String(localized: "Ink"), shader: "liquid",
                    colors: [Color(white: 0.08), Color(white: 0.30), .white]),
        CoverPreset(id: "marble", name: String(localized: "Marble"), shader: "marble",
                    colors: [.highlight, .yellowTag, .white]),
        CoverPreset(id: "topo", name: String(localized: "Topographic"), shader: "topo",
                    colors: [Color(red: 0.118, green: 0.110, blue: 0.110),   // fundo escuro do app
                             Color(red: 0.353, green: 0.329, blue: 0.325),   // linhas finas
                             .highlight]),                                   // linhas grossas
        CoverPreset(id: "silk", name: String(localized: "Silk"), shader: "silk",
                    colors: [Color(red: 0.420, green: 0.322, blue: 0.0),     // mostarda escuro
                             .yellowTag,
                             Color(red: 0.953, green: 0.871, blue: 0.604)]), // mostarda claro
        CoverPreset(id: "lightleak", name: String(localized: "Light leak"), shader: "lightLeak",
                    colors: [Color(red: 0.118, green: 0.110, blue: 0.110),   // fundo escuro do app
                             .redTag,
                             Color(red: 1.0, green: 0.890, blue: 0.702)]),   // creme
    ]

    static func find(_ id: String) -> CoverPreset? {
        all.first { $0.id == id }
    }
}

/// Desenha um preset animado. Com "Reduzir movimento" ligado, fica parado.
struct ShaderCover: View {
    let preset: CoverPreset
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let function = ShaderLibrary.default[dynamicMember: preset.shader]
        let colors = preset.colors
        // 30 fps é suficiente para algo tão lento e economiza bateria.
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { context in
            // Float perde precisão com números grandes; o resto da divisão mantém o tempo pequeno.
            let time = Float(context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600))
            Rectangle()
                .visualEffect { content, proxy in
                    content.colorEffect(function(
                        .float2(proxy.size),
                        .float(time),
                        .color(colors[0]), .color(colors[1]), .color(colors[2])
                    ))
                }
        }
    }
}

///Struct encarregada da representação vizual de um preset dentro da sheet de criação do catalogo
/// Ocupa a largura que o pai der, sempre na proporção 131:80.
struct PresetsView: View{
    let preset: CoverPreset
    var isSelected: Bool = false
    let action: () -> Void

    var body: some View{
        Button(action: action){
            ShaderCover(preset: preset)
                .aspectRatio(131.0 / 80.0, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                .overlay{
                    if isSelected {
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .strokeBorder(Color.highlight, lineWidth: 4)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(preset.name) cover")
        .accessibilityHint("Uses this animated design as the catalog cover")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview(){
    ScrollView(.horizontal){
        HStack{
            ForEach(CoverPreset.all){ preset in
                PresetsView(preset: preset){}
                    .frame(width: 131)
            }
        }
    }
}
