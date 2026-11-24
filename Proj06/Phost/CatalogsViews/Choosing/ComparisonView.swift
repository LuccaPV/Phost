//
//  ComparisonView.swift
//  Phost
//
//  Aparece na segunda passada quando o usuário mantém uma foto e as vagas já estão cheias.
//

import SwiftUI

struct ComparisonView: View {
    /// Fotos já escolhidas (com moldura).
    let picks: [Photo]
    /// A foto que acabou de ser mantida.
    let candidate: Photo
    /// Mesmo namespace do canto e do resumo: as fotos voam entre as telas.
    let namespace: Namespace.ID
    /// Devolve a foto que SAI (pode ser a nova).
    let onRemove: (Photo) -> Void

    /// Comparando a nova com uma escolhida só: lado a lado em vez de uma em cima da outra.
    @State private var sideBySide = false
    @State private var candidateDrag: CGSize = .zero
    /// Com várias escolhidas: a escolhida em que o usuário soltou a foto nova, para comparar só as duas.
    @State private var focusedPick: Photo?
    /// Escolhida que está embaixo do dedo enquanto a foto nova é arrastada.
    @State private var hoveredPick: Photo?
    /// Onde cada escolhida está na tela, para saber em qual a foto nova foi solta.
    @State private var pickFrames: [Photo.ID: CGRect] = [:]

    private static let space = "comparison"

    /// Escolhida que está sendo comparada uma a uma com a nova (a única, ou a que recebeu a foto arrastada).
    private var pairPick: Photo? { picks.count == 1 ? picks[0] : focusedPick }

    var body: some View {
        VStack(spacing: 16){
            header
            if let pairPick {
                pairLayout(with: pairPick)
            } else {
                multiLayout
            }
        }
        .padding()
        .coordinateSpace(name: Self.space)
        .animation(.snappy, value: sideBySide)
        .animation(.smooth(duration: 0.4), value: focusedPick)
        .animation(.snappy, value: hoveredPick)
    }

    private var header: some View{
        VStack(spacing: 4){
            Text(pairPick != nil ? "Which one stays?" : "Which one goes?")
                .font(.title3)
                .fontWeight(.bold)
                .accessibilityAddTraits(.isHeader)
            Text(pairPick != nil ? "Tap the photo you want to keep" : "Tap the photo you want to remove")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
    }

    // MARK: A nova contra uma escolhida

    /// Uma em cima da outra; arrastar a de baixo para o lado troca para lado a lado
    /// (e arrastar para baixo, estando lado a lado, volta).
    /// Tocar escolhe a que FICA: a outra sai.
    private func pairLayout(with pick: Photo) -> some View{
        let layout = sideBySide
            ? AnyLayout(HStackLayout(spacing: 16))
            : AnyLayout(VStackLayout(spacing: 16))
        return VStack(spacing: 12){
            layout{
                tappable(PhotoTile(photo: pick, isPick: true), remove: candidate)
                    .accessibilityLabel("Current pick")
                tappable(PhotoTile(photo: candidate), remove: pick)
                    .accessibilityLabel("New photo")
                    .offset(candidateDrag)
                    // Alta prioridade: assim o arraste cancela o toque do botão (senão soltar escolheria a foto).
                    .highPriorityGesture(
                        DragGesture(minimumDistance: 12)
                            .onChanged{ candidateDrag = $0.translation }
                            .onEnded{ value in
                                if !sideBySide && abs(value.translation.width) > 80 {
                                    sideBySide = true
                                } else if sideBySide && value.translation.height > 80 {
                                    sideBySide = false
                                }
                                withAnimation(.snappy){ candidateDrag = .zero }
                            }
                    )
                    .accessibilityAction(named: sideBySide ? "Show one above the other" : "Show side by side"){
                        sideBySide.toggle()
                    }
            }
            .frame(maxHeight: .infinity)
            if focusedPick != nil {
                // Veio de várias escolhidas: dá para desistir e voltar a ver todas.
                Button("See all picks", systemImage: "square.grid.2x2"){
                    focusedPick = nil
                    sideBySide = false
                }
                .buttonStyle(.bordered)
            } else if !sideBySide {
                Text("Drag the bottom photo to the side to see them side by side")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    // MARK: 2+ fotos: escolhidas em cima, nova embaixo

    private var multiLayout: some View{
        GeometryReader{ geo in
            VStack(spacing: 24){
                picksRow
                    .frame(maxHeight: geo.size.height * 0.4)
                tappable(PhotoTile(photo: candidate), remove: candidate)
                    .accessibilityLabel("New photo")
                    .frame(maxHeight: geo.size.height * 0.45)
                    .scaleEffect(candidateDrag == .zero ? 1 : 0.85)
                    .offset(candidateDrag)
                    .zIndex(1) // passa por cima das escolhidas enquanto é arrastada
                    // Arrastar a nova até uma escolhida abre a comparação só das duas.
                    .highPriorityGesture(
                        DragGesture(minimumDistance: 12, coordinateSpace: .named(Self.space))
                            .onChanged{ value in
                                candidateDrag = value.translation
                                hoveredPick = pick(at: value.location)
                            }
                            .onEnded{ value in
                                if let target = pick(at: value.location) {
                                    focusedPick = target
                                    sideBySide = true
                                }
                                hoveredPick = nil
                                withAnimation(.snappy){ candidateDrag = .zero }
                            }
                    )
                    .accessibilityActions{
                        ForEach(Array(picks.enumerated()), id: \.element.id){ index, pick in
                            Button("Compare with pick \(index + 1)"){
                                focusedPick = pick
                                sideBySide = true
                            }
                        }
                    }
                Text("Drag the new photo onto a pick to compare the two")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    /// Até 4 lado a lado; com mais, uma grade de 4 colunas.
    @ViewBuilder private var picksRow: some View{
        if picks.count <= 4 {
            HStack(spacing: 12){
                ForEach(picks){ pick in
                    pickTile(pick, cornerRadius: 12)
                }
            }
        } else {
            ScrollView{
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8){
                    ForEach(picks){ pick in
                        pickTile(pick, cornerRadius: 8)
                    }
                }
            }
        }
    }

    /// Escolhida na fileira: guarda a posição na tela e cresce quando a foto nova passa por cima.
    private func pickTile(_ pick: Photo, cornerRadius: CGFloat) -> some View{
        let isHovered = hoveredPick == pick
        return tappable(PhotoTile(photo: pick, isPick: true, cornerRadius: cornerRadius), remove: pick)
            .accessibilityLabel("Current pick")
            .scaleEffect(isHovered ? 1.08 : 1)
            .overlay{
                if isHovered {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.accentColor, lineWidth: 4)
                }
            }
            .onGeometryChange(for: CGRect.self){ $0.frame(in: .named(Self.space)) } action: { frame in
                pickFrames[pick.id] = frame
            }
    }

    private func pick(at location: CGPoint) -> Photo? {
        picks.first { pickFrames[$0.id]?.contains(location) == true }
    }

    private func tappable(_ tile: PhotoTile, remove: Photo) -> some View{
        Button{
            onRemove(remove)
        } label:{
            tile
                .matchedGeometryEffect(id: tile.photo.id, in: namespace)
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityAddTraits(.isImage)
    }
}

/// Encolhe um pouco a foto enquanto o dedo está nela.
private struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.snappy, value: configuration.isPressed)
    }
}
