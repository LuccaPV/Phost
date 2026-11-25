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

    /// Comparando a nova com uma escolhida só: lado a lado em vez de uma em cima da outra.
    @State private var sideBySide = false
    @State private var candidateDrag: CGSize = .zero
    /// Com várias escolhidas: a escolhida em que o usuário soltou a foto nova, para comparar só as duas.
    @State private var focusedPick: Photo?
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

    private static let space = "comparison"
    /// Respiro entre as duas fotos.
    private static let gap: CGFloat = 16
    /// Tempo segurando até as fotos crescerem. Um toque mais curto que isso escolhe a foto.
    private static let holdDuration = 0.25
    /// Quanto o dedo precisa andar para virar arraste (e deixar de valer como toque).
    private static let moveThreshold: CGFloat = 10

    /// Escolhida que está sendo comparada uma a uma com a nova (a única, ou a que recebeu a foto arrastada).
    private var pairPick: Photo? { picks.count == 1 ? picks[0] : focusedPick }

    var body: some View {
        VStack(spacing: 16){
            if !isHolding {
                header
                    .opacity(appeared ? 1 : 0)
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
        .animation(.snappy, value: sideBySide)
        .animation(.smooth(duration: 0.4), value: focusedPick)
        .animation(.snappy, value: hoveredPick)
        .animation(.spring(response: 0.42, dampingFraction: 0.85), value: isHolding)
        .animation(.snappy(duration: 0.2), value: pressedID)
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

    /// Dica do rodapé. Some enquanto o usuário segura uma foto, para as fotos usarem esse espaço.
    private func hint(_ text: LocalizedStringKey) -> some View{
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .opacity(appeared ? 1 : 0)
            .animation(.easeOut(duration: 0.3).delay(0.2), value: appeared)
            .transition(.opacity)
    }

    // MARK: A nova contra uma escolhida

    /// Uma em cima da outra; arrastar a de baixo para o lado troca para lado a lado
    /// (e arrastar para baixo, estando lado a lado, volta).
    /// Tocar escolhe a que FICA: a outra sai. Segurar qualquer uma das duas faz as duas crescerem.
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
                let layout = sideBySide
                    ? AnyLayout(HStackLayout(spacing: Self.gap))
                    : AnyLayout(VStackLayout(spacing: Self.gap))
                layout{
                    photoButton(PhotoTile(photo: pick, isPick: true, aspect: nil), remove: candidate)
                        .frame(width: size.width, height: size.height)
                        .accessibilityLabel("Current pick")
                    photoButton(PhotoTile(photo: candidate, aspect: nil), remove: pick, isCandidate: true)
                        .frame(width: size.width, height: size.height)
                        .accessibilityLabel("New photo")
                        .modifier(CandidateEntrance(appeared: appeared))
                        .offset(candidateDrag)
                        // Alta prioridade: assim o arraste cancela o toque (senão soltar escolheria a foto).
                        .accessibilityAction(named: sideBySide ? "Show one above the other" : "Show side by side"){
                            sideBySide.toggle()
                        }
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            if !isHolding {
                VStack(spacing: 8){
                    if focusedPick != nil {
                        // Veio de várias escolhidas: dá para desistir e voltar a ver todas.
                        Button("See all picks", systemImage: "square.grid.2x2"){
                            focusedPick = nil
                            sideBySide = false
                        }
                        .buttonStyle(.bordered)
                        .transition(.opacity)
                    }
                    if focusedPick == nil && !sideBySide {
                        hint("Drag the bottom photo to the side to see them side by side")
                    }
                }
            }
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
                picksRow
                    .frame(maxHeight: geo.size.height * 0.4)
                photoButton(PhotoTile(photo: candidate), remove: candidate, isCandidate: true)
                    .accessibilityLabel("New photo")
                    .frame(maxHeight: geo.size.height * 0.45)
                    .modifier(CandidateEntrance(appeared: appeared))
                    .scaleEffect(candidateDrag == .zero ? 1 : 0.85)
                    .offset(candidateDrag)
                    .zIndex(1) // passa por cima das escolhidas enquanto é arrastada
                    .accessibilityActions{
                        ForEach(Array(picks.enumerated()), id: \.element.id){ index, pick in
                            Button("Compare with pick \(index + 1)"){
                                focusedPick = pick
                                sideBySide = true
                            }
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
        return photoButton(PhotoTile(photo: pick, isPick: true, cornerRadius: cornerRadius), remove: pick)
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
            // Uma em cima da outra: arrastar para o lado põe lado a lado; lado a lado: para baixo volta.
            if !sideBySide && abs(value.translation.width) > 80 {
                sideBySide = true
            } else if sideBySide && value.translation.height > 80 {
                sideBySide = false
            }
        } else if let target = pick(at: value.location) {
            // Várias escolhidas: soltar em cima de uma abre a comparação só das duas.
            focusedPick = target
            sideBySide = true
        }
        hoveredPick = nil
        withAnimation(.snappy){ candidateDrag = .zero }
    }

    private func pick(at location: CGPoint) -> Photo? {
        picks.first { pickFrames[$0.id]?.contains(location) == true }
    }

    // MARK: Tocar e segurar

    /// Foto da comparação. Um gesto só cuida de tudo, sem gestos competindo entre si:
    /// - dedo parado e solto logo: toque, escolhe (sai `remove`);
    /// - dedo parado por `holdDuration`: na comparação de duas, as fotos crescem até soltar;
    ///   com várias escolhidas, nada acontece. Em nenhum dos casos soltar escolhe;
    /// - dedo andou mais que `moveThreshold` (só a foto nova): arrasta; soltar põe lado a lado,
    ///   volta a empilhar ou abre a comparação com a escolhida embaixo do dedo. Nunca conta como toque.
    private func photoButton(_ tile: PhotoTile, remove: Photo, isCandidate: Bool = false) -> some View{
        let id = tile.photo.id
        return tile
            .matchedGeometryEffect(id: id, in: namespace)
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
                            onRemove(remove)
                        } else if isCandidate && touchMoved && !isHolding {
                            endCandidateDrag(value)
                        }
                    }
            )
            .accessibilityAddTraits([.isButton, .isImage])
            .accessibilityAction{ onRemove(remove) }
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
