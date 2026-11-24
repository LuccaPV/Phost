//
//  CatalogView.swift
//  Phost
//
//  Created by Lucca Pivoto on 22/07/25.
//
import SwiftUI

///Struct encarregada da representação vizual do catalogo na Home.
/// Cartão no estilo da aba "Álbuns" do Fotos: capa quadrada, nome e contagem embaixo.
struct CatalogView: View{
    let catalogo: CatalogModel

    var body: some View{
        VStack(alignment: .leading, spacing: 6){
            // `Color.clear` com proporção 1:1 define o quadrado; a capa preenche e é recortada.
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay{
                    CoverView(cover: catalogo.cover)
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 2){
                Text(catalogo.title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                Text("\(catalogo.photos.count) photos")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        // O VoiceOver lê o cartão inteiro como um item só: "Viagem, 12 photos".
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(catalogo.title)
        .accessibilityValue("\(catalogo.photos.count) photos")
        .accessibilityAddTraits(.isButton)
    }
}
