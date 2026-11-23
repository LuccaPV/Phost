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
    /// Decisão pedida pelos botões, enquanto a carta do topo anima para fora.
    @State private var buttonSwipe: Bool? = nil

    private var position: Int { total - queue.count }

    var body: some View{
        Group{
            if queue.isEmpty {
                summary
            } else {
                // O tamanho da carta sai do espaço que sobra na tela, não do modelo do iPhone.
                GeometryReader{ geo in
                    let layout = CardLayout(container: geo.size)
                    Group{
                        if layout.isWide {
                            // Tela deitada: botões dos lados, a carta usa a altura inteira.
                            HStack(spacing: layout.spacing * 2){
                                nopeButton(size: layout.button)
                                cardWithIndicator(layout: layout, containerWidth: geo.size.width)
                                keepButton(size: layout.button)
                            }
                        } else {
                            VStack(spacing: layout.spacing){
                                cardWithIndicator(layout: layout, containerWidth: geo.size.width)
                                HStack(spacing: layout.button * 0.85){
                                    nopeButton(size: layout.button)
                                    keepButton(size: layout.button)
                                }
                            }
                        }
                    }
                    .disabled(buttonSwipe != nil) // evita dois toques durante a animação
                    .frame(width: geo.size.width, height: geo.size.height)
                }
            }
        }
        .navigationTitle(catalogo.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: loadQueue)
    }

    private func card(for photo: Photo, layout: CardLayout, containerWidth: CGFloat) -> some View{
        let isTop = photo == queue.first
        return StartChoosing(photo: photo,
                             cardSize: layout.card,
                             travel: containerWidth + layout.card.width,
                             buttonSwipe: isTop ? buttonSwipe : nil){ keep in
            buttonSwipe = nil
            decide(photo, keep: keep)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Photo \(position + 1) of \(total)")
        .accessibilityAddTraits(.isImage)
        .accessibilityHint("Swipe right to keep, left to discard, or use the buttons below")
        .accessibilityAction(named: "Keep"){ buttonSwipe = true }
        .accessibilityAction(named: "Nope"){ buttonSwipe = false }
        // Só a carta do topo existe para o VoiceOver.
        .accessibilityHidden(!isTop)
    }

    private func cardWithIndicator(layout: CardLayout, containerWidth: CGFloat) -> some View{
        VStack(spacing: layout.spacing){
            ZStack{
                // Só desenha as 3 de cima para não carregar a pilha inteira da galeria.
                ForEach(queue.prefix(3).reversed()){ photo in
                    card(for: photo, layout: layout, containerWidth: containerWidth)
                }
            }
            .frame(width: layout.card.width, height: layout.card.height)
            CardImageIndicator(currentImageIndex: position, imageCount: total)
                .frame(width: layout.card.width * 0.92)
                .accessibilityHidden(true) // a carta já diz "Photo X of Y"
        }
    }

    private func nopeButton(size: CGFloat) -> some View{
        Button{ buttonSwipe = false } label:{
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: size))
                .foregroundStyle(.redTag)
        }
        .accessibilityLabel("Nope")
        .accessibilityHint("Discards this photo")
    }

    private func keepButton(size: CGFloat) -> some View{
        Button{ buttonSwipe = true } label:{
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: size))
                .foregroundStyle(.greenTag)
        }
        .accessibilityLabel("Keep")
        .accessibilityHint("Keeps this photo")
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

/// Divide o espaço disponível entre a carta, o indicador e os botões.
/// A carta mantém sempre a mesma proporção e ocupa o máximo que couber.
private struct CardLayout {
    /// Largura / altura da carta (≈ a proporção original no iPhone 16).
    static let aspect: CGFloat = 0.72

    let card: CGSize
    let button: CGFloat
    let spacing: CGFloat
    /// Mais largo que alto (iPhone deitado): botões vão para os lados da carta.
    let isWide: Bool

    init(container: CGSize) {
        spacing = max(8, container.height * 0.02)
        // Botões crescem com a tela, mas nunca menores que o alvo de toque mínimo (44 pt).
        button = min(max(min(container.width, container.height) * 0.14, 44), 64)
        isWide = container.width > container.height
        let indicatorHeight: CGFloat = 4
        let availableHeight: CGFloat
        let availableWidth: CGFloat
        if isWide {
            availableHeight = container.height - indicatorHeight - spacing * 3
            availableWidth = container.width - button * 2 - spacing * 6
        } else {
            availableHeight = container.height - button - indicatorHeight - spacing * 4
            availableWidth = container.width - 24
        }
        let width = max(min(availableWidth, availableHeight * Self.aspect), 0)
        card = CGSize(width: width, height: width / Self.aspect)
    }
}
