//
//  ChoiceCountPicker.swift
//  Phost
//
//  Tela entre as duas passadas: quantas fotos o usuário quer ter no final, entre as que ele manteve.
//

import SwiftUI

struct ChoiceCountPicker: View {
    let catalogo: CatalogModel
    let onStart: (_ target: Int) -> Void

    /// Opções prontas. Cada uma precisa de pelo menos uma foto a mais que o número pedido
    /// (escolher 3 entre 3 não é escolher nada); sem isso, a opção fica escura.
    private static let options = [1, 3, 5]
    /// Quanto tempo o aviso fica na tela. Enquanto ele aparece, novos toques são ignorados
    /// (é o "cooldown"), para os avisos não se acumularem.
    private static let warningDuration: Duration = .seconds(2)

    @State private var target = 1
    /// Aviso de "não tem fotos suficientes", mostrado ao tocar numa opção escura.
    @State private var showingNotEnough = false
    /// Sobe a cada aviso mostrado: dispara a vibração e o tempo até o aviso sumir.
    @State private var warningCount = 0

    /// Fotos que ainda podem acabar escolhidas (as mantidas na primeira passada). Escolher N só faz sentido
    /// se houver mais que N; senão o app iria direto para o resultado, sem nada para escolher.
    private var photoCount: Int { catalogo.photosInPlay }

    private func isAvailable(_ count: Int) -> Bool { count < photoCount }

    var body: some View {
        ScrollView{
            VStack(alignment: .leading, spacing: 20){
                photoStrip
                Text("How many photos would you like to choose?")
                    .font(.title2)
                    .fontWeight(.bold)
                    .accessibilityAddTraits(.isHeader)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: Self.options.count), spacing: 12){
                    ForEach(Self.options, id: \.self){ count in
                        optionCard(count)
                    }
                }
                if showingNotEnough {
                    Label("You don't have that many photos", systemImage: "exclamationmark.circle.fill")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(.redTag)
                        .frame(maxWidth: .infinity)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding()
            .animation(.snappy, value: target)
            .animation(.snappy, value: showingNotEnough)
        }
        .sensoryFeedback(.error, trigger: warningCount)
        // O aviso some sozinho depois de `warningDuration`; aí um novo toque mostra ele de novo.
        .task(id: warningCount){
            guard warningCount > 0 else { return }
            try? await Task.sleep(for: Self.warningDuration)
            showingNotEnough = false
        }
        .safeAreaInset(edge: .bottom){
            Button{
                onStart(target)
            } label:{
                Text("Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .tint(.highlight)
            // Catálogo com 1 foto: nenhuma opção serve, então não dá para começar.
            .disabled(!isAvailable(target))
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.bar)
        }
    }

    /// Faixa com as fotos mantidas em destaque: cartões 3:4 grandes, com sombra.
    /// Poucas fotos ficam centralizadas; muitas rolam de lado, de borda a borda da tela.
    private var photoStrip: some View{
        let tile = CGSize(width: 112, height: 150)
        return GeometryReader{ geo in
            ScrollView(.horizontal, showsIndicators: false){
                HStack(spacing: 10){
                    ForEach(catalogo.sortedPhotos.filter { $0.isKept == true }.prefix(30)){ photo in
                        AssetImage(assetID: photo.assetID, pointSize: tile, mode: .fitOverBlur)
                            .frame(width: tile.width, height: tile.height)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 12) // espaço para a sombra não ser cortada
                .frame(minWidth: geo.size.width)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(height: tile.height + 24)
        // Anula o padding lateral da tela para a faixa ir de borda a borda.
        .padding(.horizontal, -16)
        .accessibilityHidden(true)
    }

    private func optionCard(_ count: Int) -> some View{
        let isSelected = target == count
        let isAvailable = isAvailable(count)
        return Button{
            if isAvailable {
                target = count
                showingNotEnough = false
            } else {
                showNotEnoughWarning()
            }
        } label:{
            VStack(spacing: 10){
                StackIllustration(count: count)
                    .frame(height: 48)
                Text("\(count) photos")
                    .font(.subheadline)
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay{
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 3)
            }
        }
        .buttonStyle(.plain)
        // Não usa `.disabled`: o toque precisa chegar para dar o aviso.
        .opacity(isAvailable ? 1 : 0.4)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// A opção continua escura e não é escolhida; só avisa (vibração + texto, e voz no VoiceOver).
    /// Se o aviso ainda está na tela, o toque é ignorado: nada de avisos empilhados.
    private func showNotEnoughWarning(){
        guard !showingNotEnough else { return }
        showingNotEnough = true
        warningCount += 1
        AccessibilityNotification.Announcement(String(localized: "You don't have that many photos")).post()
    }
}

/// Desenho das opções: 1, 3 ou 5 fotos empilhadas.
private struct StackIllustration: View {
    let count: Int

    var body: some View {
        ZStack(alignment: .leading){
            ForEach((0..<count).reversed(), id: \.self){ index in
                tile
                    .offset(x: CGFloat(index) * 6)
                    .opacity(1 - Double(index) * 0.12)
            }
        }
        // Centraliza a pilha considerando o deslocamento das cartas de trás.
        .offset(x: -CGFloat(count - 1) * 3)
        .accessibilityHidden(true)
    }

    private var tile: some View{
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(.background)
            .overlay{
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(.secondary, lineWidth: 2)
            }
            .overlay{
                Image(systemName: "photo")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .frame(width: 52, height: 40)
    }
}
