//
//  ChoosingComponents.swift
//  Phost
//
//  Peças usadas nas telas de escolha.
//

import SwiftUI

// MARK: - Sombra das fotos escolhidas

/// As fotos escolhidas "flutuam" um pouco acima do resto: uma sombra curta e mais firme rente à foto
/// e outra larga e suave embaixo. O tamanho acompanha o canto arredondado, que já acompanha o
/// tamanho da foto (canto pequeno no canto da carta, maior no resumo).
/// No modo escuro uma sombra preta some contra o fundo preto: lá ela vira um brilho claro e suave em volta.
struct PickShadow: ViewModifier {
    /// Desligada, a foto fica sem sombra (as que não são escolhidas).
    var isOn = true
    var cornerRadius: CGFloat = 12
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        if !isOn {
            content
        } else if colorScheme == .dark {
            content
                .shadow(color: .white.opacity(0.10), radius: cornerRadius * 0.25)
                .shadow(color: .white.opacity(0.16), radius: cornerRadius * 1.2)
        } else {
            content
                .shadow(color: .black.opacity(0.14), radius: cornerRadius * 0.2, y: cornerRadius * 0.1)
                .shadow(color: .black.opacity(0.22), radius: cornerRadius * 1.1, y: cornerRadius * 0.6)
        }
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
            .modifier(PickShadow(isOn: isPick, cornerRadius: cornerRadius))
    }

    @ViewBuilder private var shape: some View {
        if let aspect {
            Color.clear.aspectRatio(aspect, contentMode: .fit)
        } else {
            Color.clear
        }
    }
}

// MARK: - Botão redondo de decisão

/// Botão circular de manter/descartar. No iOS 26 usa o vidro (Liquid Glass) tingido;
/// antes disso, o estilo preenchido padrão.
struct DecisionButtonStyle: ViewModifier {
    let tint: Color
    func body(content: Content) -> some View {
        filled(content)
            .buttonBorderShape(.circle)
            .tint(tint)
    }

    @ViewBuilder private func filled(_ content: Content) -> some View {
        if #available(iOS 26, *) {
            content.buttonStyle(.glassProminent)
        } else {
            content.buttonStyle(.borderedProminent)
        }
    }
}
