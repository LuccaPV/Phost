//
//  ComparisonView.swift
//  Phost
//
//  Aparece na segunda passada quando o usuário mantém uma foto e as vagas já estão cheias.
//

import SwiftUI
import SwiftData

struct ComparisonView: View {
    /// Fotos já escolhidas (com moldura).
    let picks: [Photo]
    /// A foto que acabou de ser mantida.
    let candidate: Photo
    /// Mesmo namespace do canto e do resumo: as fotos voam entre as telas.
    let namespace: Namespace.ID
    /// Devolve a foto que SAI (pode ser a nova).
    let onRemove: (Photo) -> Void


    /// Onde a foto nova fica em relação à escolhida, na comparação de duas.
    /// Arrastar a foto nova para um lado a leva para lá.
    enum Placement: CaseIterable {
        case below, above, left, right
        var isSideBySide: Bool { self == .left || self == .right }
    }
    @State private var placement: Placement = .below
    private var sideBySide: Bool { placement.isSideBySide }
    @State private var candidateDrag: CGSize = .zero
    /// Com várias escolhidas: a escolhida comparada 1 contra 1 com a nova (tocada, ou onde a nova foi
    /// solta). Fica com quem mostra a tela: o "Comparar com outras" mora no menu "…" da barra.
    @Binding var focusedPick: Photo?
    /// Dicas em cinza à mostra (a pessoa ficou parada na tela).
    @Environment(\.idleHintsVisible) private var hintsVisible
    /// Ampliar uma foto em tela cheia (botão no canto de cada foto do 1 contra 1).
    /// Recebe a foto e onde ela está na tela (a tela cheia sai dali e volta para lá).
    let onZoom: (Photo, CGRect?) -> Void
    /// Onde cada foto do 1 contra 1 está na tela. Classe: guardar não redesenha a tela.
    @State private var zoomFrames = PhotoFrames()
    /// Escolhida que está embaixo do dedo enquanto a foto nova é arrastada.
    @State private var hoveredPick: Photo?
    /// Onde cada escolhida está na tela, para saber em qual a foto nova foi solta.
    @State private var pickFrames: [Photo.ID: CGRect] = [:]
    /// Entrada da tela: o título desce, a foto nova volta pela direita (por onde a carta saiu) e a dica aparece.
    @State private var appeared = false
    /// Foto com o dedo em cima. Volta a `nil` sozinho quando o dedo sai ou o gesto é cancelado.
    @GestureState private var pressedID: PersistentIdentifier?
    /// O dedo ficou parado na foto além de `holdDuration` na comparação de duas fotos:
    /// as duas crescem até o máximo que cabe na tela.
    @State private var isHolding = false
    /// O dedo ficou parado além de `holdDuration` na tela com várias escolhidas. Lá segurar não amplia,
    /// mas soltar depois disso também não escolhe: só o toque rápido escolhe.
    @State private var pressExpired = false
    /// O dedo andou (arrastando a foto nova ou rolando): não conta como toque nem como segurar.
    @State private var touchMoved = false
    /// Bolo das outras escolhidas aberto (comparação de duas): as fotos escurecem atrás da fila.
    @State private var isPileOpen = false
    /// Largura do rodapé: espaço para a fila do bolo aberto.
    @State private var footerWidth: CGFloat = 0

    private static let space = "comparison"
    /// Respiro entre as duas fotos.
    private static let gap: CGFloat = 16
    /// Tempo segurando até as fotos crescerem. Um toque mais curto que isso escolhe a foto.
    private static let holdDuration = 0.25
    /// Quanto o dedo precisa andar para virar arraste (e deixar de valer como toque).
    private static let moveThreshold: CGFloat = 10
    /// Quanto a foto nova precisa ser arrastada para mudar de lado.
    private static let placementThreshold: CGFloat = 80

    /// Nome da ação do VoiceOver para levar a foto nova a cada lado.
    private static func moveActionName(_ place: Placement) -> LocalizedStringKey {
        switch place {
        case .below: "Move the new photo below"
        case .above: "Move the new photo above"
        case .left: "Move the new photo to the left"
        case .right: "Move the new photo to the right"
        }
    }

    /// Escolhida que está sendo comparada uma a uma com a nova (a única, ou a que recebeu a foto arrastada).
    private var pairPick: Photo? { picks.count == 1 ? picks[0] : focusedPick }

    var body: some View {
        VStack(spacing: 16){
            if !isHolding {
                header
                    .opacity(appeared ? (isPileOpen ? 0.3 : 1) : 0)
                    .offset(y: appeared ? 0 : -16)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            if let pairPick {
                pairLayout(with: pairPick)
            } else {
                multiLayout
            }
        }
        .padding()
        .coordinateSpace(name: Self.space)
        .animation(.snappy, value: placement)
        .animation(.smooth(duration: 0.4), value: focusedPick)
        // Voltou para todas as escolhidas (pelo menu "…"): a nova volta para baixo delas.
        .onChange(of: focusedPick){ _, pick in if pick == nil { placement = .below } }
        .animation(.snappy, value: hoveredPick)
        .animation(.spring(response: 0.42, dampingFraction: 0.85), value: isHolding)
        .animation(.snappy(duration: 0.2), value: pressedID)
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: isPileOpen)
        .sensoryFeedback(.impact(weight: .light), trigger: isHolding){ _, holding in holding }
        // Segurar: se o dedo continua parado na foto depois do tempo, as fotos crescem
        // (só na comparação de duas). Quando o dedo sai, tudo volta ao normal.
        .task(id: pressedID){
            guard pressedID != nil else {
                isHolding = false
                touchMoved = false
                pressExpired = false
                return
            }
            guard (try? await Task.sleep(for: .seconds(Self.holdDuration))) != nil else { return }
            guard pressedID != nil && !touchMoved else { return }
            if pairPick != nil {
                isHolding = true
            } else {
                pressExpired = true
            }
        }
        .onAppear{
            withAnimation(.spring(response: 0.55, dampingFraction: 0.8)){
                appeared = true
            }
        }
    }

    private var header: some View{
        VStack(spacing: 4){
            // A pergunta é sempre a mesma: a escolha é sobre quais fotos ficam. Com várias
            // escolhidas, tocar numa abre o 1 contra 1 com a nova, que decide qual fica.
            Text("Which one stays?")
                .font(.title3)
                .fontWeight(.bold)
                .accessibilityAddTraits(.isHeader)
            // No 1 contra 1, a dica também conta que segurar amplia as duas fotos.
            // Só com a pessoa parada; fora isso, as fotos usam o espaço dela.
            if hintsVisible {
                Group{
                    if pairPick != nil {
                        Text("Tap the photo you'd like to keep. Touch and hold to enlarge both.")
                    } else {
                        Text("Tap a pick to compare it with the new photo")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .transition(.opacity)
            }
        }
        .multilineTextAlignment(.center)
    }

    /// Dica do rodapé. Só aparece com a pessoa parada (e some enquanto ela segura uma foto):
    /// fora isso, as fotos usam esse espaço.
    @ViewBuilder private func hint(_ text: LocalizedStringKey) -> some View{
        if hintsVisible {
            Text(text)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .transition(.opacity)
        }
    }

    // MARK: A nova contra uma escolhida

    /// A foto nova pode ficar embaixo, em cima, à esquerda ou à direita da escolhida: arrastar
    /// a foto nova para um lado a leva para lá. Tocar escolhe a que FICA: a outra sai.
    /// Segurar qualquer uma das duas faz as duas crescerem.
    private func pairLayout(with pick: Photo) -> some View{
        VStack(spacing: 12){
            GeometryReader{ geo in
                // Metade do espaço para cada foto, com o respiro entre elas.
                let slot = sideBySide
                    ? CGSize(width: (geo.size.width - Self.gap) / 2, height: geo.size.height)
                    : CGSize(width: geo.size.width, height: (geo.size.height - Self.gap) / 2)
                // Normal: cartão 3:4 dentro da metade. Segurando: a metade inteira (a foto aparece
                // inteira e o maior possível, com o fundo desfocado completando o resto).
                let size = isHolding ? slot : Self.fit(aspect: 3.0 / 4.0, in: slot)
                // Centro de cada metade. As fotos são posicionadas (e não empilhadas), assim trocar
                // de lado anima as duas deslizando para o lugar novo.
                let first = sideBySide
                    ? CGPoint(x: slot.width / 2, y: geo.size.height / 2)
                    : CGPoint(x: geo.size.width / 2, y: slot.height / 2)
                let second = sideBySide
                    ? CGPoint(x: slot.width + Self.gap + slot.width / 2, y: geo.size.height / 2)
                    : CGPoint(x: geo.size.width / 2, y: slot.height + Self.gap + slot.height / 2)
                let candidateFirst = placement == .above || placement == .left
                ZStack{
                    photoButton(PhotoTile(photo: pick, isPick: true, aspect: nil)){ onRemove(candidate) }
                        .frame(width: size.width, height: size.height)
                        .onGeometryChange(for: CGRect.self){ $0.frame(in: .global) } action: { [zoomFrames] in
                            zoomFrames.frames[pick.id] = $0
                        }
                        .overlay(alignment: .bottomTrailing){ zoomButton(pick) }
                        .accessibilityLabel("Current pick")
                        .accessibilityAction(named: "Zoom in"){ onZoom(pick, zoomFrames.frames[pick.id]) }
                        .position(candidateFirst ? second : first)
                    // Por último no ZStack: passa por cima da escolhida enquanto é arrastada.
                    photoButton(PhotoTile(photo: candidate, aspect: nil), isCandidate: true){ onRemove(pick) }
                        .frame(width: size.width, height: size.height)
                        .onGeometryChange(for: CGRect.self){ $0.frame(in: .global) } action: { [zoomFrames] in
                            zoomFrames.frames[candidate.id] = $0
                        }
                        .overlay(alignment: .bottomTrailing){ zoomButton(candidate) }
                        .accessibilityLabel("New photo")
                        .accessibilityAction(named: "Zoom in"){ onZoom(candidate, zoomFrames.frames[candidate.id]) }
                        .position(candidateFirst ? first : second)
                        .modifier(CandidateEntrance(appeared: appeared))
                        .offset(candidateDrag)
                        .accessibilityActions{
                            ForEach(Placement.allCases.filter { $0 != placement }, id: \.self){ place in
                                Button(Self.moveActionName(place)){ placement = place }
                            }
                        }
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            if !isHolding {
                if picks.count > 1 {
                    // As outras escolhidas num bolo: segurar abre a fila e soltar numa delas
                    // a coloca no lugar da comparada (que volta para o bolo).
                    let others = picks.filter { $0 != pick }
                    HStack(alignment: .center){
                        PicksPile(picks: others,
                                  pileWidth: max(footerWidth * 0.12, 36),
                                  rowWidth: footerWidth,
                                  namespace: namespace,
                                  growsUp: true,
                                  onOpenChange: { isPileOpen = $0 }){ newPick in
                            focusedPick = newPick
                        }
                        Spacer(minLength: 0)
                    }
                    .zIndex(1) // a fila aberta passa por cima das fotos
                    .onGeometryChange(for: CGFloat.self){ $0.size.width } action: { footerWidth = $0 }
                    .transition(.opacity)
                } else {
                    hint("Drag the new photo up, down or to the sides to move it")
                }
            }
        }
    }

    /// Botão de ampliar no canto da foto: na comparação, os detalhes (foco, olhos fechados) decidem.
    /// Fica fora do gesto da foto, então tocar nele não escolhe a foto. Some enquanto o dedo segura
    /// as fotos ou o bolo está aberto.
    @ViewBuilder private func zoomButton(_ photo: Photo) -> some View{
        if !isHolding && !isPileOpen && candidateDrag == .zero {
            Button{ onZoom(photo, zoomFrames.frames[photo.id]) } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.footnote.weight(.semibold))
                    .frame(width: 20, height: 20)
            }
            .modifier(ZoomButtonStyle())
            .padding(8)
            .transition(.opacity)
            .accessibilityHidden(true) // no VoiceOver vira a ação "Ampliar" da foto
        }
    }

    /// Maior retângulo com a proporção `aspect` (largura ÷ altura) que cabe em `box`.
    private static func fit(aspect: CGFloat, in box: CGSize) -> CGSize {
        box.width / max(box.height, 1) > aspect
            ? CGSize(width: box.height * aspect, height: box.height)
            : CGSize(width: box.width, height: box.width / aspect)
    }

    // MARK: 2+ fotos: escolhidas em cima, nova embaixo

    private var multiLayout: some View{
        GeometryReader{ geo in
            VStack(spacing: 24){
                // Sem a dica do rodapé, as fotos ficam com o espaço dela.
                picksRow
                    .frame(maxHeight: geo.size.height * (hintsVisible ? 0.4 : 0.43))
                // Com várias escolhidas, a foto nova só é arrastada; quem decide é o 1 contra 1.
                photoButton(PhotoTile(photo: candidate), isCandidate: true)
                    .accessibilityLabel("New photo")
                    .frame(maxHeight: geo.size.height * (hintsVisible ? 0.45 : 0.5))
                    .modifier(CandidateEntrance(appeared: appeared))
                    .scaleEffect(candidateDrag == .zero ? 1 : 0.85)
                    .offset(candidateDrag)
                    .zIndex(1) // passa por cima das escolhidas enquanto é arrastada
                    .accessibilityActions{
                        ForEach(Array(picks.enumerated()), id: \.element.id){ index, pick in
                            Button("Compare with pick \(index + 1)"){ compare(with: pick) }
                        }
                    }
                hint("Drag the new photo onto a pick to compare the two")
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
        return photoButton(PhotoTile(photo: pick, isPick: true, cornerRadius: cornerRadius)){ compare(with: pick) }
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

    /// Fim do arraste da foto nova.
    private func endCandidateDrag(_ value: DragGesture.Value){
        if pairPick != nil {
            // A direção em que a foto nova foi mais arrastada decide o lado para onde ela vai.
            let dx = value.translation.width, dy = value.translation.height
            if abs(dx) > abs(dy), abs(dx) > Self.placementThreshold {
                placement = dx > 0 ? .right : .left
            } else if abs(dy) > Self.placementThreshold {
                placement = dy > 0 ? .below : .above
            }
        } else if let target = pick(at: value.location) {
            // Várias escolhidas: soltar em cima de uma abre a comparação só das duas.
            compare(with: target)
        }
        hoveredPick = nil
        withAnimation(.snappy){ candidateDrag = .zero }
    }

    private func pick(at location: CGPoint) -> Photo? {
        picks.first { pickFrames[$0.id]?.contains(location) == true }
    }

    // MARK: Tocar e segurar

    /// Abre o 1 contra 1 da foto nova com uma das escolhidas (tocando nela ou soltando a nova em cima).
    private func compare(with pick: Photo){
        focusedPick = pick
        placement = .right
    }

    /// Foto da comparação. Um gesto só cuida de tudo, sem gestos competindo entre si:
    /// - dedo parado e solto logo: toque, chama `onTap` (no 1 contra 1, escolhe a que fica;
    ///   com várias escolhidas, abre o 1 contra 1 com a tocada);
    /// - dedo parado por `holdDuration`: na comparação de duas, as fotos crescem até soltar;
    ///   com várias escolhidas, nada acontece. Em nenhum dos casos soltar escolhe;
    /// - dedo andou mais que `moveThreshold` (só a foto nova): arrasta; soltar põe lado a lado,
    ///   volta a empilhar ou abre a comparação com a escolhida embaixo do dedo. Nunca conta como toque.
    private func photoButton(_ tile: PhotoTile, isCandidate: Bool = false,
                             onTap: (() -> Void)? = nil) -> some View{
        let id = tile.photo.id
        return tile
            .matchedGeometryEffect(id: id, in: namespace)
            // Bolo aberto: as fotos escurecem para a fila se destacar.
            .overlay{
                RoundedRectangle(cornerRadius: tile.cornerRadius, style: .continuous)
                    .fill(.black.opacity(isPileOpen ? 0.55 : 0))
                    .allowsHitTesting(false)
            }
            .scaleEffect(pressedID == id && !isHolding && !touchMoved ? 0.96 : 1)
            .contentShape(Rectangle())
            // Simultâneo para não travar a rolagem da grade de escolhidas (com mais de 4).
            .simultaneousGesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
                    .updating($pressedID){ _, state, _ in state = id }
                    .onChanged{ value in
                        // Depois que as fotos cresceram, mexer o dedo não vira arraste.
                        if !touchMoved && !isHolding
                            && hypot(value.translation.width, value.translation.height) > Self.moveThreshold {
                            touchMoved = true
                        }
                        guard isCandidate, touchMoved, !isHolding else { return }
                        candidateDrag = value.translation
                        if pairPick == nil { hoveredPick = pick(at: value.location) }
                    }
                    .onEnded{ value in
                        if !touchMoved && !isHolding && !pressExpired {
                            onTap?()
                        } else if isCandidate && touchMoved && !isHolding {
                            endCandidateDrag(value)
                        }
                    }
            )
            .accessibilityAddTraits(onTap != nil ? [.isButton, .isImage] : .isImage)
            .accessibilityAction{ onTap?() }
    }
}

/// Vidro no iOS 26; material desfocado antes.
private struct ZoomButtonStyle: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.buttonStyle(.glass).buttonBorderShape(.circle)
        } else {
            content.buttonStyle(.plain)
                .padding(8)
                .background(.regularMaterial, in: Circle())
        }
    }
}

/// A foto nova volta pela direita, de onde a carta saiu ao ser mantida, já um pouco inclinada.
private struct CandidateEntrance: ViewModifier {
    let appeared: Bool

    func body(content: Content) -> some View {
        content
            .offset(x: appeared ? 0 : 260)
            .rotationEffect(.degrees(appeared ? 0 : 10))
            .opacity(appeared ? 1 : 0)
    }
}
