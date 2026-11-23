//
//  CardImageIndicator.swift
//  Phost
//
//  Created by Lucca Pivoto on 31/07/25.
//
import SwiftUI

///Struct responsavel por informar o usuario de qual imagem ele esta, quantas ele passou e quantas ainda possui a frente(Responsivo ao numero de imagens passadas como parametro na instancia.)
struct CardImageIndicator: View{
    let currentImageIndex: Int
    let imageCount: Int
    /// Acima disso as cápsulas ficariam finas demais; mostra uma barra de progresso no lugar.
    private let maxCapsules = 12

    var body: some View{
        Group{
            if imageCount > maxCapsules {
                ProgressView(value: Double(currentImageIndex), total: Double(imageCount))
                    .tint(.highlight)
            } else {
                HStack(spacing: 6){
                    ForEach(0 ..< imageCount, id: \.self){ index in
                        Capsule()
                            .foregroundStyle(currentImageIndex == index ? .highlight : .complementar)
                            .frame(height: 4)
                    }
                }
            }
        }
        .frame(width: SizeConstants.cardWidth - 28)
        .padding(.top, 8)
    }
}

#Preview {
    CardImageIndicator(currentImageIndex: 1, imageCount: 6)
}
