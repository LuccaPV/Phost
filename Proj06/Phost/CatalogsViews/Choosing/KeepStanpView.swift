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

    private func stamp(_ text: String, color: Color) -> some View{
        Text(text)
            .font(.system(size: 28 * scale, weight: .heavy))
            .foregroundStyle(color)
            .overlay {
                RoundedRectangle(cornerRadius: 4 * scale)
                    .stroke(color, lineWidth: 5 * scale)
                    .frame(width: 100 * scale, height: 48 * scale)
            }
    }
}

#Preview{
    KeepStanpView(xOffSet: 60, cutoff: 150, cardWidth: 373)
}
