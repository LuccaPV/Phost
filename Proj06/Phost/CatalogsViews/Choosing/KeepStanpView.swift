//
//  KeepStanpView.swift
//  Phost
//
//  Created by Lucca Pivoto on 31/07/25.
//

import SwiftUI

/// Carimbos "KEEP" e "NOPE" que aparecem conforme a carta é arrastada.
/// O tamanho acompanha a largura da carta.
struct KeepStanpView: View{
    let xOffSet: CGFloat
    /// Distância em que o carimbo fica totalmente visível.
    let cutoff: CGFloat
    let cardWidth: CGFloat

    /// 1 na carta de referência (~373 pt, iPhone 16); menor ou maior em outras telas.
    private var scale: CGFloat { cardWidth / 373 }
    private var progress: Double { Double(xOffSet / max(cutoff, 1)) }

    var body: some View{
        HStack{
            stamp("KEEP", color: .greenTag)
                .rotationEffect(.degrees(-45))
                .opacity(progress)
            Spacer()
            stamp("NOPE", color: .redTag)
                .rotationEffect(.degrees(50))
                .opacity(-progress)
        }
        .padding(40 * scale)
    }

    /// O carimbo faz parte do desenho da carta: escala com ela, não com o Dynamic Type.
    /// A borda abraça o texto, então palavras de tamanhos diferentes (inglês/português) cabem.
    private func stamp(_ text: LocalizedStringKey, color: Color) -> some View{
        Text(text)
            .font(.system(size: 28 * scale, weight: .heavy))
            .foregroundStyle(color)
            .fixedSize()
            .padding(.horizontal, 10 * scale)
            .padding(.vertical, 4 * scale)
            .overlay {
                RoundedRectangle(cornerRadius: 4 * scale, style: .continuous)
                    .stroke(color, lineWidth: 5 * scale)
            }
    }
}

#Preview{
    KeepStanpView(xOffSet: 60, cutoff: 150, cardWidth: 373)
}
