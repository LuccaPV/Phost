//
//  PicksPile.swift
//  Phost
//
//  Bolo das escolhidas da segunda passada. Aparece no canto da carta e na comparação.
//  Segurando, ele abre em fila; deslizando o dedo, a foto embaixo dele levanta; soltando
//  em cima de uma, ela é devolvida para quem usa o bolo (`onRelease`).
//

import SwiftUI

struct PicksPile: View{
    let picks: [Photo]
    /// Largura de cada foto no bolo fechado.
    let pileWidth: CGFloat
    /// Espaço que a fila aberta pode ocupar: as fotos dividem essa largura.
    let rowWidth: CGFloat
    let namespace: Namespace.ID
    /// Para onde a fila cresce ao abrir: para baixo (canto da carta) ou para cima (rodapé da comparação).
    var growsUp = false
    /// Avisa quando o bolo abre e fecha (quem usa escurece o que está atrás).
    var onOpenChange: (Bool) -> Void = { _ in }
    /// Escolhida em que o dedo foi solto.
    let onRelease: (Photo) -> Void

    /// Dedo no bolo (volta a `false` sozinho quando o dedo sai).
    @GestureState private var isPressing = false
    /// Bolo aberto: as escolhidas em fila, maiores.
    @State private var isOpen = false
    /// Foto da fila aberta que está embaixo do dedo (levanta).
    @State private var hovered: Int?

    var body: some View{
        let openWidth = Self.openWidth(rowWidth: rowWidth, count: picks.count)
        let anchor: Alignment = growsUp ? .bottomLeading : .topLeading
        // O espaço ocupado no layout é sempre o do bolo fechado: aberto, a fila passa por cima do resto.
        let closed = PicksCorner.closedSize(pileWidth: pileWidth, count: picks.count)
        Color.clear
            .frame(width: closed.width, height: closed.height)
            .overlay(alignment: anchor){
                PicksCorner(picks: picks,
                            pileWidth: pileWidth,
                            openWidth: openWidth,
                            isOpen: isOpen,
                            hovered: isOpen ? hovered : nil,
                            namespace: namespace)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .updating($isPressing){ _, pressing, _ in pressing = true }
                            .onChanged{ value in
                                // Só depois de o dedo deslizar um pouco: segurar e soltar parado não escolhe nada.
                                guard isOpen,
                                      hovered != nil || hypot(value.translation.width, value.translation.height) > 12
                                else { return }
                                let index = Self.index(at: value.location, openWidth: openWidth, count: picks.count)
                                if index != hovered { hovered = index }
                            }
                            .onEnded{ _ in
                                if isOpen, let index = hovered, picks.indices.contains(index) {
                                    onRelease(picks[index])
                                }
                                hovered = nil
                            }
                    )
                    .accessibilityActions{
                        ForEach(Array(picks.enumerated()), id: \.element.id){ index, pick in
                            Button("Compare with pick \(index + 1)"){ onRelease(pick) }
                        }
                    }
            }
            .animation(.spring(response: 0.45, dampingFraction: 0.8), value: isOpen)
            .sensoryFeedback(.impact(weight: .light), trigger: isOpen){ _, open in open }
            // Uma batidinha a cada foto nova embaixo do dedo.
            .sensoryFeedback(.selection, trigger: hovered){ _, hovered in hovered != nil }
            // Segurar um instante abre; soltar fecha.
            .task(id: isPressing){
                guard isPressing else {
                    isOpen = false
                    hovered = nil
                    return
                }
                guard (try? await Task.sleep(for: .milliseconds(150))) != nil else { return }
                if isPressing { isOpen = true }
            }
            .onChange(of: isOpen){ _, open in onOpenChange(open) }
            // Saiu da tela aberto (ex.: soltar abriu a comparação): avisa que fechou, senão quem
            // usa o bolo continuaria escurecido.
            .onDisappear{ if isOpen { onOpenChange(false) } }
    }

    /// Largura de cada escolhida com o bolo aberto: todas cabem em fila em `rowWidth`.
    private static func openWidth(rowWidth: CGFloat, count: Int) -> CGFloat {
        let n = CGFloat(max(count, 1))
        let available = rowWidth - PicksCorner.platePadding * 2
        return max(min((available - PicksCorner.openGap * (n - 1)) / n, rowWidth * 0.32), 0)
    }

    /// Qual foto da fila aberta está embaixo do dedo (medido a partir da borda da placa).
    /// Fora da fila, nenhuma.
    private static func index(at point: CGPoint, openWidth: CGFloat, count: Int) -> Int? {
        let start = PicksCorner.platePadding
        let height = openWidth / 0.75
        // Uma faixa um pouco maior que a fila, para o dedo não "cair" dela à toa.
        guard point.y > start - 24, point.y < start + height + 32 else { return nil }
        let slot = openWidth + PicksCorner.openGap
        let position = point.x - start + PicksCorner.openGap / 2
        guard position >= 0 else { return nil }
        let index = Int(position / slot)
        return index < count ? index : nil
    }
}

/// Desenho do bolo: as escolhidas empilhadas (fechado) ou em fila (aberto), sobre uma placa de vidro.
/// Com mais de 3, o bolo mostra 3 e um "+N".
private struct PicksCorner: View{
    let picks: [Photo]
    /// Largura de cada foto no bolo (fechado).
    let pileWidth: CGFloat
    /// Largura de cada foto na fila (aberto).
    let openWidth: CGFloat
    let isOpen: Bool
    /// Foto da fila embaixo do dedo: só ela levanta.
    var hovered: Int? = nil
    let namespace: Namespace.ID

    /// Camadas que aparecem no bolo; as mais antigas ficam escondidas embaixo e viram "+N".
    private static let pileLayers = 3
    /// Espaço entre as fotos com o bolo aberto.
    static let openGap: CGFloat = 10
    /// Folga da placa de vidro em volta das fotos.
    static let platePadding: CGFloat = 8
    /// Inclinação de cada camada, de cima para baixo: a de cima reta, as de baixo um pouco tortas.
    private static let pileAngles: [Double] = [0, -6, 5]
    /// Maior inclinação do bolo: quanto as fotos tortas passam do quadro.
    private static let maxAngle = Angle.degrees(6)

    /// Tamanho do bolo fechado, com a placa.
    static func closedSize(pileWidth: CGFloat, count: Int) -> CGSize {
        let layers = min(count, pileLayers)
        let height = pileWidth / 0.75
        let spill = spill(width: pileWidth, height: height, angle: maxAngle)
        return CGSize(width: pileWidth + pileWidth * 0.09 * CGFloat(max(layers - 1, 0)) + (platePadding + spill.width) * 2,
                      height: height + (platePadding + spill.height) * 2)
    }

    var body: some View{
        let count = picks.count
        let layers = min(count, Self.pileLayers)
        let hidden = isOpen ? 0 : count - layers
        let width = isOpen ? openWidth : pileWidth
        let height = width / 0.75
        let step = pileWidth * 0.09
        let contentWidth = isOpen
            ? openWidth * CGFloat(count) + Self.openGap * CGFloat(max(count - 1, 0))
            : pileWidth + step * CGFloat(max(layers - 1, 0))
        let spill = isOpen ? .zero : Self.spill(width: pileWidth, height: height, angle: Self.maxAngle)
        ZStack(alignment: .topLeading){
            ForEach(Array(picks.enumerated()), id: \.element.id){ index, pick in
                // Posição no bolo: 0 é a de baixo das visíveis; negativo, escondida embaixo de todas.
                let layer = index - hidden
                let fromTop = layers - 1 - max(layer, 0)
                PhotoTile(photo: pick, isPick: true, cornerRadius: isOpen ? 10 : 6)
                    .matchedGeometryEffect(id: pick.id, in: namespace)
                    .frame(width: width)
                    .rotationEffect(.degrees(isOpen ? 0 : Self.pileAngles[min(fromTop, Self.pileAngles.count - 1)]))
                    .scaleEffect(Self.lift(index, hovered: hovered).scale, anchor: .bottom)
                    .offset(x: isOpen ? CGFloat(index) * (openWidth + Self.openGap) : CGFloat(max(layer, 0)) * step,
                            y: isOpen ? -Self.lift(index, hovered: hovered).rise * height : CGFloat(max(layer, 0)) * step * 0.4)
                    .zIndex(index == hovered ? 1 : 0)
                    .opacity(layer < 0 ? 0 : 1)
            }
        }
        .frame(width: contentWidth, height: height, alignment: .topLeading)
        .overlay(alignment: .topTrailing){
            if hidden > 0 {
                Text(verbatim: "+\(hidden)")
                    .font(.caption2)
                    .fontWeight(.bold)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(.regularMaterial, in: Capsule())
                    .offset(x: 10, y: -10)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        // Placa de vidro: separa as escolhidas do que está atrás, seja qual for a cor.
        .padding(.horizontal, Self.platePadding + spill.width)
        .padding(.vertical, Self.platePadding + spill.height)
        .modifier(GlassPlate(cornerRadius: isOpen ? 18 : 14))
        .animation(.snappy, value: picks.map(\.id))
        .animation(.spring(response: 0.25, dampingFraction: 0.65), value: hovered)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Your picks so far")
        .accessibilityValue("\(picks.count) photos")
    }

    /// Só a foto embaixo do dedo levanta (cresce e sobe); as outras ficam paradas.
    private static func lift(_ index: Int, hovered: Int?) -> (scale: CGFloat, rise: CGFloat) {
        index == hovered ? (1.15, 0.12) : (1, 0)
    }

    /// Quanto uma foto girada passa do próprio quadro, para cada lado.
    private static func spill(width: CGFloat, height: CGFloat, angle: Angle) -> CGSize {
        let a = abs(angle.radians)
        return CGSize(width: max(0, (width * cos(a) + height * sin(a) - width) / 2),
                      height: max(0, (width * sin(a) + height * cos(a) - height) / 2))
    }
}

/// Fundo de vidro arredondado: Liquid Glass no iOS 26, material desfocado antes disso.
/// Fica atrás das fotos (no `.background`): aplicado nelas, o vidro deixava as fotos meio
/// transparentes e a borda dele aparecia através da foto levantada.
private struct GlassPlate: ViewModifier{
    let cornerRadius: CGFloat

    func body(content: Content) -> some View{
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content.background{
            if #available(iOS 26, *) {
                Color.clear.glassEffect(.regular, in: shape)
            } else {
                shape.fill(.ultraThinMaterial)
            }
        }
    }
}
