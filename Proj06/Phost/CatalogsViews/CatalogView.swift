//
//  CatalogView.swift
//  Phost
//
//  Created by Lucca Pivoto on 22/07/25.
//
import SwiftUI

///Struct encarregada da representação vizual do catalogo na Home
struct CatalogView: View{
    let catalogo: CatalogModel
    var body: some View{
        HStack(spacing: 16){
            // Moldura e capa nas mesmas proporções do design original (140x110 com capa 110x83),
            // mas medidas pela largura da lista em vez de pontos fixos.
            RoundedRectangle(cornerRadius: 20)
                .foregroundStyle(Color.complementar)
                .aspectRatio(140.0 / 110.0, contentMode: .fit)
                .overlay{
                    GeometryReader{ frame in
                        CoverView(cover: catalogo.cover)
                            .frame(width: frame.size.width * 110 / 140,
                                   height: frame.size.height * 83 / 110)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                // ~36% da largura da lista; o teto evita capas gigantes em paisagem ou iPad.
                .containerRelativeFrame(.horizontal){ width, _ in min(width * 0.36, 160) }
            Text(catalogo.title)
                .font(.system(size: 24))
                .fontWeight(.semibold)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
        }
        // O VoiceOver lê a linha inteira como um item só: "Viagem, 12 photos".
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(catalogo.title)
        .accessibilityValue("\(catalogo.photos.count) photos")
    }
}
