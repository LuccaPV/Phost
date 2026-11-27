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
                if let status {
                    Label{ status.text } icon: { Image(systemName: status.symbol) }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(status.isFinished ? Color.highlight : .secondary)
                        .lineLimit(1)
                }
            }
        }
        // O VoiceOver lê o cartão inteiro como um item só: "Viagem, 12 photos, 3 chosen".
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(catalogo.title)
        .accessibilityValue(accessibilityValue)
        .accessibilityAddTraits(.isButton)
    }

    /// Onde a escolha parou: quantas foram escolhidas, quantas faltam ou que ela está no meio.
    /// Catálogo sem nenhuma decisão não mostra nada.
    private var status: (text: Text, symbol: String, isFinished: Bool)? {
        if catalogo.isChoiceFinished && !catalogo.hasUndecided {
            return (Text("\(catalogo.keptPhotos.count) chosen"), "checkmark.circle.fill", true)
        }
        guard catalogo.isChoiceInProgress else { return nil }
        let left = catalogo.undecidedPhotos.count
        return (left > 0 ? Text("\(left) left") : Text("In progress"), "circle.dashed", false)
    }

    private var accessibilityValue: Text {
        if let status {
            Text("\(Text("\(catalogo.photos.count) photos")), \(status.text)")
        } else {
            Text("\(catalogo.photos.count) photos")
        }
    }
}
