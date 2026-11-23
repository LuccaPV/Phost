//
//  CardStackView.swift
//  Phost
//
//  Created by Lucca Pivoto on 31/07/25.
//
import SwiftUI
import SwiftData

/// Pilha de cartas com as fotos do catálogo que ainda não foram decididas.
struct CardStackView: View{
    @Environment(\.modelContext) private var context
    let catalogo: CatalogModel

    /// Fotos que faltam decidir; a primeira é a carta do topo.
    @State private var queue: [Photo] = []
    @State private var total = 0

    var body: some View{
        VStack{
            if queue.isEmpty {
                summary
            } else {
                ZStack{
                    // Só desenha as 3 de cima para não carregar a pilha inteira da galeria.
                    ForEach(queue.prefix(3).reversed()){ photo in
                        StartChoosing(photo: photo){ keep in
                            decide(photo, keep: keep)
                        }
                    }
                }
                CardImageIndicator(currentImageIndex: total - queue.count, imageCount: total)
            }
        }
        .navigationTitle(catalogo.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: loadQueue)
    }

    private var summary: some View{
        let kept = catalogo.photos.filter { $0.isKept == true }.count
        let noped = catalogo.photos.filter { $0.isKept == false }.count
        return ContentUnavailableView{
            Label("All done!", systemImage: "checkmark.seal.fill")
        } description: {
            Text("\(kept) kept · \(noped) nope")
        } actions: {
            Button("Start over", action: startOver)
                .buttonStyle(.borderedProminent)
                .tint(.highlight)
        }
    }
}

private extension CardStackView{
    func loadQueue(){
        queue = catalogo.sortedPhotos.filter { $0.isKept == nil }
        total = queue.count
    }

    func decide(_ photo: Photo, keep: Bool){
        photo.isKept = keep
        queue.removeAll { $0 == photo }
        save()
    }

    /// Apaga as decisões e começa de novo com todas as fotos.
    func startOver(){
        for photo in catalogo.photos { photo.isKept = nil }
        save()
        loadQueue()
    }

    func save(){
        do{
            try context.save()
        } catch{
            print("Erro ao salvar a escolha: \(error.localizedDescription)")
        }
    }
}
