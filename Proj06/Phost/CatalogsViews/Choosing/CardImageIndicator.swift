//
//  CardImageIndicator.swift
//  Proj06
//
//  Created by Lucca Pivoto on 31/07/25.
//
import SwiftUI
import Foundation


///Struct responsavel por informar o usuario de qual imagem ele esta, quantas ele passou e quantas ainda possui a frente(Responsivo ao numero de imagens passadas como parametro na instancia.)
struct CardImageIndicator: View{
    let currentImageIndex: Int
    let imageCount: Int
    var body: some View{
        HStack(){
            ForEach( 0 ..< imageCount, id: \.self){ index in
                Capsule()
                    .foregroundStyle(currentImageIndex == index ? .highlight : .complementar)
                    .frame(width: imageIndicatorWidth , height: 4)
                    .padding(.top , 8)
            }
        }
    }
}

private extension CardImageIndicator{
    var imageIndicatorWidth: CGFloat{
        return SizeConstants.cardWidth / CGFloat(imageCount) - 28
    }
}

#Preview {
    CardImageIndicator(currentImageIndex: 1, imageCount: 5)
}
