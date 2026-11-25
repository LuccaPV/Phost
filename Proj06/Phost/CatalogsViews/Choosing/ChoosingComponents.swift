//
//  ChoosingComponents.swift
//  Phost
//
//  Peças usadas nas telas de escolha.
//

import SwiftUI

// MARK: - Moldura das fotos escolhidas

/// Moldura das fotos já escolhidas: preta no modo claro, branca no escuro (contrasta com o fundo do app).
/// Se as bordas da foto forem da mesma cor da moldura (foto branca no escuro / preta no claro),
/// a moldura vira cinza para não sumir.
struct PickBorder: ViewModifier {
    let assetID: String
    var cornerRadius: CGFloat = 12
    var lineWidth: CGFloat = 3

    @Environment(\.colorScheme) private var colorScheme
    @State private var edgeLuminance: Double?

    func body(content: Content) -> some View {
        content
            .overlay{
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(color, lineWidth: lineWidth)
            }
            .task(id: assetID){
                edgeLuminance = await PhotoLibrary.edgeLuminance(for: assetID)
            }
    }

    private var color: Color {
        let isDark = colorScheme == .dark
        guard let luminance = edgeLuminance else { return isDark ? .white : .black }
        if isDark && luminance > 0.8 { return .gray }   // foto clara: branco sumiria
        if !isDark && luminance < 0.2 { return .gray }  // foto escura: preto sumiria
        return isDark ? .white : .black
    }
}

extension View {
    func pickBorder(_ assetID: String, cornerRadius: CGFloat = 12, lineWidth: CGFloat = 3) -> some View {
        modifier(PickBorder(assetID: assetID, cornerRadius: cornerRadius, lineWidth: lineWidth))
    }
}

// MARK: - Foto em cartão

/// Foto da galeria num cartão 3:4 com cantos contínuos. Ocupa o espaço que o pai der.
struct PhotoTile: View {
    let photo: Photo
    var isPick = false
    var cornerRadius: CGFloat = 12
    /// Formato do cartão. `nil`: ocupa o espaço que receber (quem usa define o tamanho com `.frame`).
    var aspect: CGFloat? = 3.0 / 4.0

    var body: some View {
        shape
            .overlay{
                AssetImage(assetID: photo.assetID, pointSize: CGSize(width: 600, height: 800), mode: .fitOverBlur)
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .modifier(OptionalPickBorder(assetID: photo.assetID, isOn: isPick, cornerRadius: cornerRadius))
    }

    @ViewBuilder private var shape: some View {
        if let aspect {
            Color.clear.aspectRatio(aspect, contentMode: .fit)
        } else {
            Color.clear
        }
    }
}

private struct OptionalPickBorder: ViewModifier {
    let assetID: String
    let isOn: Bool
    let cornerRadius: CGFloat
    func body(content: Content) -> some View {
        if isOn {
            content.pickBorder(assetID, cornerRadius: cornerRadius)
        } else {
            content
        }
    }
}

// MARK: - Botão redondo de decisão

/// Botão circular de manter/descartar. No iOS 26 usa o vidro (Liquid Glass) tingido;
/// antes disso, o estilo preenchido padrão.
struct DecisionButtonStyle: ViewModifier {
    let tint: Color
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.circle)
                .tint(tint)
        } else {
            content
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.circle)
                .tint(tint)
        }
    }
}
