//
//  ChoosingView.swift
//  Phost
//
//  Fluxo de escolha:
//  1. Primeira passada: swipe livre por todas as fotos ainda não decididas (começa direto, sem perguntas).
//  2. O usuário diz quantas fotos quer no final, já sabendo quantas manteve
//     (com 0 ou 1 mantida não há o que perguntar: vai direto ao resumo).
//  3. Segunda passada (só se sobrarem mais mantidas do que o número pedido): passa pelas mantidas;
//     cada "manter" ocupa uma vaga no canto; com as vagas cheias, abre a comparação.
//  4. Resumo com as escolhidas.
//

import SwiftUI
import SwiftData

struct ChoosingView: View{
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let catalogo: CatalogModel

    private enum Phase: Equatable {
        /// Quantas fotos ficam no final. Aparece depois da primeira passada.
        case setup
        case firstPass
        case secondPass
        case comparing(Photo)
        case done
    }

    @State private var phase: Phase = .setup
    /// Quantas fotos o usuário quer no final.
    @State private var target = 1
    /// Fotos que faltam na passada atual; a primeira é a carta do topo.
    @State private var queue: [Photo] = []
    @State private var total = 0
    /// Escolhidas da segunda passada (as do canto).
    @State private var picks: [Photo] = []
    /// Decisão pedida pelos botões, enquanto a carta do topo anima para fora.
    @State private var buttonSwipe: Bool? = nil
    /// Dedo na carta: esconde as escolhidas do canto para ver a foto inteira.
    @State private var isTouchingCard = false
    // Gatilhos de vibração e da animação dos ícones.
    @State private var keepCount = 0
    @State private var nopeCount = 0
    /// Muda a cada passada. Entra na identidade das cartas para que uma foto que volta na passada seguinte
    /// ganhe uma carta nova, e não reaproveite a que já tinha saído da tela.
    @State private var round = 0
    /// Liga as miniaturas das escolhidas (canto, comparação e resumo) para elas voarem de uma tela para a outra.
    @Namespace private var picksNamespace

    /// Fotos já decididas na passada atual. Conta no momento da decisão, sem esperar a carta sair
    /// da tela (antes, a barra e o número só mudavam no fim da animação, meio segundo depois).
    @State private var decided = 0

    private var position: Int { min(decided, total) }

    init(catalogo: CatalogModel) {
        self.catalogo = catalogo
        if catalogo.hasUndecided {
            // Começa direto na primeira passada; a quantidade é perguntada depois dela.
            let undecided = catalogo.sortedPhotos.filter { $0.isKept == nil }
            _phase = State(initialValue: .firstPass)
            _queue = State(initialValue: undecided)
            _total = State(initialValue: undecided.count)
        } else if catalogo.isChoiceFinished {
            // Escolha terminada: abre direto no resultado.
            let kept = catalogo.sortedPhotos.filter { $0.isKept == true }
            _phase = State(initialValue: .done)
            _picks = State(initialValue: kept)
            _target = State(initialValue: max(kept.count, 1))
        } else if let savedTarget = catalogo.choiceTarget {
            // Saiu no meio da segunda passada: ela recomeça ao abrir (no `onAppear`), com a mesma
            // quantidade, entre as mantidas que sobraram (as descartadas nela já ficaram com ✗).
            _target = State(initialValue: savedTarget)
            _phase = State(initialValue: .secondPass)
        } else {
            // Saiu na tela da pergunta (primeira passada feita, quantidade ainda não escolhida): volta para ela.
            _phase = State(initialValue: .setup)
        }
    }

    var body: some View{
        Group{
            switch phase {
            case .setup:
                ChoiceCountPicker(catalogo: catalogo){ target in
                    self.target = target
                    catalogo.choiceTarget = target
                    save()
                    startSecondPass()
                }
                // Volta para a pergunta depois de sair: se só uma foto foi mantida, não há o que perguntar.
                .onAppear{
                    if catalogo.sortedPhotos.filter({ $0.isKept == true }).count <= 1 { askHowMany() }
                }
            case .firstPass, .secondPass:
                swipeScreen
            case .comparing(let candidate):
                ComparisonView(picks: picks, candidate: candidate, namespace: picksNamespace){ removed in
                    resolve(candidate: candidate, removed: removed)
                }
                .transition(.opacity)
            case .done:
                summary
            }
        }
        .animation(.snappy, value: phase)
        // Retomando a segunda passada: monta a fila (ou vai direto ao resultado, se não sobrou o que escolher).
        .onAppear{
            if phase == .secondPass && queue.isEmpty && picks.isEmpty { startSecondPass() }
        }
        .navigationTitle(catalogo.title)
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.impact(weight: .medium), trigger: keepCount)
        .sensoryFeedback(.impact(weight: .light), trigger: nopeCount)
        .sensoryFeedback(.success, trigger: phase == .done)
    }

    // MARK: Swipe

    private var swipeScreen: some View{
        // O tamanho da carta sai do espaço que sobra na tela, não do modelo do iPhone.
        GeometryReader{ geo in
            let layout = CardLayout(container: geo.size)
            VStack(spacing: layout.spacing){
                passHeader
                if layout.isWide {
                    // Tela deitada: botões dos lados, a carta usa a altura inteira.
                    HStack(spacing: layout.spacing * 2){
                        decisionButton(keep: false, size: layout.button)
                        cardArea(layout: layout, containerWidth: geo.size.width)
                        decisionButton(keep: true, size: layout.button)
                    }
                } else {
                    cardArea(layout: layout, containerWidth: geo.size.width)
                    HStack(spacing: layout.button * 0.85){
                        decisionButton(keep: false, size: layout.button)
                        decisionButton(keep: true, size: layout.button)
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private var passHeader: some View{
        VStack(spacing: 2){
            if phase == .secondPass {
                Text("Pick your \(target) favorites")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                // Só aparece quando já há escolhida no canto (antes disso não há o que esconder),
                // no singular até haver mais de uma.
                if !picks.isEmpty {
                    Group{
                        if picks.count == 1 {
                            Text("Touch and hold the photo to hide your pick")
                        } else {
                            Text("Touch and hold the photo to hide your picks")
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .transition(.opacity)
                }
            } else {
                Text("Keep every photo you like")
                    .font(.subheadline)
                    .fontWeight(.semibold)
            }
        }
        .multilineTextAlignment(.center)
        .frame(height: CardLayout.headerHeight)
        .animation(.easeOut(duration: 0.25), value: picks.count)
    }

    private func cardArea(layout: CardLayout, containerWidth: CGFloat) -> some View{
        VStack(spacing: layout.spacing){
            ZStack(alignment: .topLeading){
                ZStack{
                    // Só desenha as 3 de cima para não carregar a pilha inteira da galeria.
                    ForEach(queue.prefix(3).reversed()){ photo in
                        card(for: photo, layout: layout, containerWidth: containerWidth)
                    }
                }
                .frame(width: layout.card.width, height: layout.card.height)
                // As escolhidas ficam no canto da carta durante a segunda passada.
                // Segurando a carta, elas recolhem para o canto (somem, encolhem e desfocam) em vez de sumir de uma vez.
                if phase == .secondPass && !picks.isEmpty {
                    PicksCorner(picks: picks, width: layout.card.width * 0.24, namespace: picksNamespace)
                        .padding(10)
                        .opacity(isTouchingCard ? 0 : 1)
                        .scaleEffect(isTouchingCard ? 0.7 : 1, anchor: .topLeading)
                        .blur(radius: isTouchingCard ? 8 : 0)
                        .transition(.opacity)
                        .allowsHitTesting(false)
                }
            }
            .animation(.smooth(duration: 0.35), value: isTouchingCard)
            progress
                .frame(width: layout.card.width * 0.92)
        }
    }

    private func card(for photo: Photo, layout: CardLayout, containerWidth: CGFloat) -> some View{
        let isTop = photo == queue.first
        return StartChoosing(photo: photo,
                             cardSize: layout.card,
                             travel: containerWidth + layout.card.width,
                             buttonSwipe: isTop ? buttonSwipe : nil,
                             onTouchChanged: { isTouchingCard = $0 },
                             onDecide: { keep in
                                 if keep { keepCount += 1 } else { nopeCount += 1 }
                                 decided += 1
                             }){ keep in
            buttonSwipe = nil
            decide(photo, keep: keep)
        }
        .id(round) // o ForEach já separa por foto; aqui só zera a carta quando a passada muda
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Photo \(position + 1) of \(total)")
        .accessibilityAddTraits(.isImage)
        .accessibilityHint("Swipe right to keep, left to discard, or use the buttons below")
        .accessibilityAction(named: "Keep"){ buttonSwipe = true }
        .accessibilityAction(named: "Nope"){ buttonSwipe = false }
        // Só a carta do topo existe para o VoiceOver.
        .accessibilityHidden(!isTop)
    }

    /// Barra de progresso + "X de 20", como no desenho. A barra cresce com uma mola e o número rola,
    /// os dois no mesmo instante em que a foto é decidida.
    private var progress: some View{
        let fraction = total > 0 ? CGFloat(position) / CGFloat(total) : 0
        return VStack(spacing: 6){
            Capsule()
                .fill(.fill.tertiary)
                .frame(height: 6)
                .overlay(alignment: .leading){
                    GeometryReader{ bar in
                        Capsule()
                            .fill(Color.highlight)
                            .frame(width: max(bar.size.width * fraction, fraction > 0 ? 6 : 0))
                    }
                }
                .clipShape(Capsule())
            Text("\(position) of \(total)")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(position)))
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.75), value: position)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress")
        .accessibilityValue("\(position) of \(total)")
    }

    private func decisionButton(keep: Bool, size: CGFloat) -> some View{
        Button{
            buttonSwipe = keep
        } label:{
            Image(systemName: keep ? "checkmark" : "xmark")
                .font(.system(size: size * 0.4, weight: .bold))
                .frame(width: size * 0.7, height: size * 0.7)
                .symbolEffect(.bounce, value: keep ? keepCount : nopeCount)
        }
        .modifier(DecisionButtonStyle(tint: keep ? .greenTag : .redTag))
        .disabled(buttonSwipe != nil) // evita dois toques durante a animação
        .accessibilityLabel(keep ? "Keep" : "Nope")
        .accessibilityHint(keep ? "Keeps this photo" : "Discards this photo")
    }

    // MARK: Resumo

    private var summary: some View{
        GeometryReader{ geo in
            ScrollView{
                VStack(spacing: 20){
                    VStack(spacing: 8){
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 44))
                            .foregroundStyle(.tint)
                            .accessibilityHidden(true)
                        // O título é o próprio resultado, no singular ou plural conforme as fotos escolhidas.
                        Group{
                            if picks.isEmpty {
                                Text("No photos chosen")
                            } else if picks.count > 1 {
                                Text("Chosen photos")
                            } else {
                                Text("Chosen photo")
                            }
                        }
                        .font(.title2)
                        .fontWeight(.bold)
                        .accessibilityAddTraits(.isHeader)
                    }
                    picksShowcase(in: geo.size)
                    Button("Start over", action: startOver)
                        .buttonStyle(.bordered)
                }
                .padding()
                // Ocupa a tela toda para as fotos ficarem no meio dela; com texto grande, rola.
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
        }
        .safeAreaInset(edge: .bottom){
            Button{
                dismiss()
            } label:{
                Text("Done")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .tint(.highlight)
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.bar)
        }
    }

    /// As escolhidas em destaque, centralizadas, em fileiras de até 3.
    /// O tamanho sai do espaço da tela: uma foto sozinha fica grande, várias dividem a largura.
    private func picksShowcase(in container: CGSize) -> some View{
        let columns = min(max(picks.count, 1), 3)
        let rows = Int((Double(picks.count) / Double(columns)).rounded(.up))
        let spacing: CGFloat = 12
        let availableWidth = container.width - 32 - spacing * CGFloat(columns - 1)
        // Metade da altura da tela para as fotos; o resto fica para o título e os botões.
        let availableHeight = container.height * 0.5 - spacing * CGFloat(max(rows - 1, 0))
        let byWidth = availableWidth / CGFloat(columns)
        let byHeight = availableHeight / CGFloat(max(rows, 1)) * 0.75 // cartão 3:4
        let tileWidth = max(min(byWidth, byHeight, columns == 1 ? container.width * 0.7 : .infinity), 60)
        let chunks = stride(from: 0, to: picks.count, by: columns).map { Array(picks[$0..<min($0 + columns, picks.count)]) }

        return VStack(spacing: spacing){
            ForEach(chunks, id: \.first?.id){ row in
                HStack(spacing: spacing){
                    ForEach(row){ pick in
                        PhotoTile(photo: pick, isPick: true, cornerRadius: 14)
                            .matchedGeometryEffect(id: pick.id, in: picksNamespace)
                            .frame(width: tileWidth)
                            .shadow(color: .black.opacity(0.2), radius: 10, y: 5)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(picks.count > 1 ? "Chosen photos" : "Chosen photo")
        .accessibilityValue("\(picks.count) photos")
    }
}

// MARK: - Fluxo

private extension ChoosingView{
    /// Primeira passada: todas as fotos que ainda não têm decisão.
    func startFirstPass(){
        round += 1
        queue = catalogo.sortedPhotos.filter { $0.isKept == nil }
        total = queue.count
        decided = 0
        if queue.isEmpty {
            askHowMany()
        } else {
            phase = .firstPass
        }
    }

    /// Fim da primeira passada: pergunta quantas fotos ficam no final. Com 0 ou 1 mantida
    /// não há escolha a fazer, então vai direto ao resumo.
    func askHowMany(){
        catalogo.choiceTarget = nil
        catalogo.isChoiceFinished = false
        save()
        let kept = catalogo.sortedPhotos.filter { $0.isKept == true }
        guard kept.count > 1 else {
            target = 1
            picks = kept
            finish()
            return
        }
        phase = .setup
    }

    /// Segunda passada: só as mantidas, e só se forem mais do que o número pedido.
    func startSecondPass(){
        let kept = catalogo.sortedPhotos.filter { $0.isKept == true }
        picks = []
        guard kept.count > target else {
            picks = kept
            finish()
            return
        }
        round += 1
        queue = kept
        total = kept.count
        decided = 0
        phase = .secondPass
    }

    /// Chamado quando a carta termina de sair da tela (o progresso já andou no `onDecide`).
    func decide(_ photo: Photo, keep: Bool){
        queue.removeAll { $0 == photo }
        switch phase {
        case .firstPass:
            photo.isKept = keep
            save()
            if queue.isEmpty { askHowMany() }
        case .secondPass:
            if !keep {
                photo.isKept = false
                save()
            } else if picks.count < target {
                picks.append(photo)          // ainda tem vaga: vai para o canto
            } else {
                phase = .comparing(photo)    // vagas cheias: compara
                return
            }
            if queue.isEmpty { finish() }
        default:
            break
        }
    }

    /// Resultado da comparação: `removed` sai; se não for a nova, a nova entra no lugar dela.
    func resolve(candidate: Photo, removed: Photo){
        removed.isKept = false
        if removed != candidate, let index = picks.firstIndex(of: removed) {
            picks[index] = candidate
        }
        save()
        if queue.isEmpty {
            finish()
        } else {
            phase = .secondPass
        }
    }

    func finish(){
        for pick in picks { pick.isKept = true }
        catalogo.isChoiceFinished = true
        save()
        // Com animação explícita, as miniaturas do canto/comparação voam até o lugar delas no resumo.
        withAnimation(.smooth(duration: 0.55)){
            phase = .done
        }
    }

    /// Apaga as decisões e volta para o começo da primeira passada.
    func startOver(){
        catalogo.resetChoices()
        save()
        picks = []
        startFirstPass()
    }

    func save(){
        do{
            try context.save()
        } catch{
            print("Erro ao salvar a escolha: \(error.localizedDescription)")
        }
    }
}

// MARK: - Escolhidas no canto

/// Miniaturas das escolhidas sobre o canto da carta (como no desenho "End").
/// Com mais de 4, mostra 3 e um "+N".
private struct PicksCorner: View{
    let picks: [Photo]
    let width: CGFloat
    let namespace: Namespace.ID

    var body: some View{
        let visible = picks.count > 4 ? Array(picks.prefix(3)) : picks
        HStack(spacing: 6){
            ForEach(visible){ pick in
                PhotoTile(photo: pick, isPick: true, cornerRadius: 8)
                    .matchedGeometryEffect(id: pick.id, in: namespace)
                    .frame(width: visible.count > 2 ? width * 0.75 : width)
            }
            if picks.count > 4 {
                Text(verbatim: "+\(picks.count - 3)")
                    .font(.caption)
                    .fontWeight(.bold)
                    .padding(6)
                    .background(.regularMaterial, in: Capsule())
            }
        }
        .shadow(color: .black.opacity(0.25), radius: 6, y: 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Your picks so far")
        .accessibilityValue("\(picks.count) photos")
    }
}

// MARK: - Layout

/// Divide o espaço disponível entre o título da passada, a carta, o progresso e os botões.
/// A carta mantém sempre a mesma proporção e ocupa o máximo que couber.
private struct CardLayout {
    /// Largura / altura da carta (≈ a proporção original no iPhone 16).
    static let aspect: CGFloat = 0.72
    static let headerHeight: CGFloat = 40
    static let progressHeight: CGFloat = 30

    let card: CGSize
    let button: CGFloat
    let spacing: CGFloat
    /// Mais largo que alto (iPhone deitado): botões vão para os lados da carta.
    let isWide: Bool

    init(container: CGSize) {
        spacing = max(8, container.height * 0.015)
        // Botões crescem com a tela, mas nunca menores que o alvo de toque mínimo (44 pt).
        button = min(max(min(container.width, container.height) * 0.16, 52), 72)
        isWide = container.width > container.height
        let fixed = Self.headerHeight + Self.progressHeight
        let availableHeight: CGFloat
        let availableWidth: CGFloat
        if isWide {
            availableHeight = container.height - fixed - spacing * 4
            availableWidth = container.width - button * 2 - spacing * 6
        } else {
            availableHeight = container.height - fixed - button - spacing * 5
            availableWidth = container.width - 24
        }
        let width = max(min(availableWidth, availableHeight * Self.aspect), 0)
        card = CGSize(width: width, height: width / Self.aspect)
    }
}
