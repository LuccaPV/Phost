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
    /// "Visualizar no catálogo" no resumo: a foto a destacar no catálogo, que reaparece ao fechar esta tela.
    let onReveal: ([String]) -> Void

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
    /// Bolo das escolhidas aberto: a carta escurece atrás da fila.
    @State private var isPileOpen = false
    /// Comparação aberta pelo bolo: começa já com a escolhida em que o dedo foi solto.
    @State private var comparisonFocus: Photo?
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

    /// Compartilhar e salvar cópias das escolhidas, com o aviso na cápsula do topo.
    @State private var exporter = PhotoExporter()
    @State private var showingStartOverConfirmation = false
    /// Dispara a animação dos brilhos do resumo.
    @State private var celebrate = 0
    /// Descartadas esperando a confirmação para sair da galeria.
    @State private var discardedToDelete: [String] = []

    /// Uma decisão que dá para desfazer: como a escolha estava logo antes dela.
    private struct UndoStep {
        /// A foto decidida: volta para o topo da fila.
        let photo: Photo
        /// Para que lado a carta saiu (ela volta por ali).
        let keep: Bool
        /// Passada em que a decisão foi tomada.
        let phase: Phase
        let picks: [Photo]
        let total: Int
        let decided: Int
        /// ✓/✗ das fotos que a decisão podia mudar (a decidida e as escolhidas do canto).
        let marks: [(photo: Photo, isKept: Bool?)]
        let choiceTarget: Int?
        let isChoiceFinished: Bool
    }
    /// Decisões desta passada, da mais antiga para a mais nova. Zera quando começa outra passada
    /// ou quando a quantidade muda (aí a fila é remontada e não dá mais para voltar no tempo).
    @State private var undoStack: [UndoStep] = []
    /// Cartas saindo da tela agora: a decisão já foi tomada mas ainda não foi registrada.
    /// Desfazer espera elas saírem, para não desfazer a decisão errada.
    @State private var cardsLeaving = 0
    /// Carta que voltou pelo "Desfazer" e de que lado ela entra.
    @State private var returning: (id: Photo.ID, keep: Bool)?
    @State private var undoCount = 0

    /// Foto aberta em tela cheia para ampliar (pela carta ou pela comparação).
    @State private var zoomed: ZoomRequest?

    /// Dicas em cinza à mostra (a pessoa ficou parada). Escondidas, a carta usa o espaço delas.
    @State private var hintsVisible = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    /// Altura das linhas do cabeçalho, acompanhando o tamanho do texto.
    @ScaledMetric(relativeTo: .subheadline) private var titleLineHeight: CGFloat = 22
    @ScaledMetric(relativeTo: .caption) private var hintLineHeight: CGFloat = 18

    /// Decisão tomada na tela cheia: vale quando ela termina de fechar (a carta sai em seguida).
    @State private var pendingZoomDecision: Bool?
    /// Onde a carta está na tela: a foto em tela cheia sai dela e volta para ela.
    @State private var cardFrame: CGRect = .zero

    /// Pedido de tela cheia. Leva junto tudo o que ela precisa: o conteúdo da tela cheia não
    /// enxergava com segurança o estado atual da fila.
    private struct ZoomRequest: Identifiable {
        let photo: Photo
        /// Onde a foto está na tela (a foto voa dali e volta para lá).
        let sourceFrame: CGRect?
        /// Aberta pela carta do topo: a tela cheia mostra o ✗ e o ✓, do mesmo tamanho dos da carta.
        /// `nil`: aberta pela comparação, sem botões.
        let decisionButtonSize: CGFloat?
        var id: Photo.ID { photo.id }
    }

    /// Abre a carta do topo em tela cheia (botão de ampliar, toque duplo ou VoiceOver).
    private func zoomCard(_ photo: Photo, buttonSize: CGFloat){
        guard zoomed == nil else { return }
        presentWithoutAnimation{
            zoomed = ZoomRequest(photo: photo, sourceFrame: cardFrame, decisionButtonSize: buttonSize)
        }
    }

    /// A tela cheia terminou de fechar. Se a pessoa decidiu lá, a carta sai agora para o lado
    /// escolhido, como se fosse o botão: a foto pousa na carta e a carta segue viagem.
    private func zoomClosed(_ request: ZoomRequest){
        presentWithoutAnimation{ zoomed = nil }
        if let keep = pendingZoomDecision, isSwiping, queue.first?.id == request.photo.id, buttonSwipe == nil {
            buttonSwipe = keep
        }
        pendingZoomDecision = nil
    }

    private var position: Int { min(decided, total) }

    init(catalogo: CatalogModel, onReveal: @escaping ([String]) -> Void = { _ in }) {
        self.catalogo = catalogo
        self.onReveal = onReveal
        if catalogo.hasUndecided {
            // Começa direto na primeira passada; a quantidade é perguntada depois dela.
            let undecided = catalogo.undecidedPhotos
            _phase = State(initialValue: .firstPass)
            _queue = State(initialValue: undecided)
            _total = State(initialValue: undecided.count)
        } else if catalogo.isChoiceFinished {
            // Escolha terminada: abre direto no resultado.
            let kept = catalogo.keptPhotos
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
                    if catalogo.keptPhotos.count <= 1 { askHowMany() }
                }
            case .firstPass, .secondPass:
                swipeScreen
            case .comparing(let candidate):
                ComparisonView(picks: picks, candidate: candidate, namespace: picksNamespace,
                               onRemove: { removed in resolve(candidate: candidate, removed: removed) },
                               focusedPick: $comparisonFocus,
                               onZoom: { photo, frame in
                                   guard zoomed == nil else { return }
                                   presentWithoutAnimation{
                                       zoomed = ZoomRequest(photo: photo, sourceFrame: frame, decisionButtonSize: nil)
                                   }
                               })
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
        // As dicas em cinza (aqui e na comparação) só aparecem depois de 5 s sem tocar na tela.
        .idleHints(isVisible: $hintsVisible)
        .navigationTitle(catalogo.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar{
            // Nas telas sem os botões de decisão (pergunta, comparação, resumo), o "Desfazer" fica na barra.
            if showsToolbarUndo {
                ToolbarItem(placement: .topBarTrailing){
                    Button("Undo", systemImage: "arrow.uturn.backward", action: undo)
                        .tint(.accentColor)
                        .disabled(!canUndo)
                        .accessibilityHint("Brings back the last photo you decided")
                }
            }
            if isChoosingFavorites {
                ToolbarItem(placement: .topBarTrailing){ choiceMenu }
            }
        }
        // Tela cheia para ampliar, sem exportar: aqui a pessoa está escolhendo, não levando a foto.
        // A apresentação do sistema é instantânea e transparente: a animação é a da própria tela cheia.
        .fullScreenCover(item: $zoomed){ request in
            PhotoLightbox(assetIDs: [request.photo.assetID], showsExport: false,
                          sourceFrame: { _ in request.sourceFrame },
                          onClosed: { zoomClosed(request) }){ _, close in
                // Aberta pela carta: os mesmos ✗ e ✓ da tela de escolha, para decidir ali mesmo.
                if let size = request.decisionButtonSize {
                    HStack(spacing: size * 0.85){
                        zoomDecisionButton(keep: false, size: size){ pendingZoomDecision = false; close() }
                        zoomDecisionButton(keep: true, size: size){ pendingZoomDecision = true; close() }
                    }
                    .padding(.bottom, 12)
                }
            }
            .presentationBackground(.clear)
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: keepCount)
        .sensoryFeedback(.impact(weight: .light), trigger: nopeCount)
        .sensoryFeedback(.impact(weight: .light), trigger: undoCount)
        // Só ao chegar no resumo (desfazer a partir dele não comemora).
        .sensoryFeedback(trigger: phase == .done){ _, isDone in isDone ? .success : nil }
    }

    // MARK: Desfazer

    private var isSwiping: Bool { phase == .firstPass || phase == .secondPass }

    private var showsToolbarUndo: Bool { !isSwiping && !undoStack.isEmpty }

    private var canUndo: Bool { !undoStack.isEmpty && cardsLeaving == 0 && buttonSwipe == nil }

    /// Botão do meio, entre o ✗ e o ✓: menor e neutro, para não competir com as decisões.
    private func undoButton(size: CGFloat) -> some View{
        Button(action: undo){
            Image(systemName: "arrow.uturn.backward")
                .font(.system(size: size * 0.32, weight: .semibold))
                .frame(width: size * 0.5, height: size * 0.5)
                .symbolEffect(.bounce, value: undoCount)
        }
        .modifier(UndoButtonStyle())
        .disabled(!canUndo)
        // O vidro desabilitado quase não muda de cara: sem o esmaecido, parecia sempre ativo.
        .opacity(canUndo ? 1 : 0.4)
        .animation(.easeOut(duration: 0.2), value: canUndo)
        .accessibilityLabel("Undo")
        .accessibilityHint("Brings back the last photo you decided")
    }


    // MARK: Menu "…"

    /// Segunda passada ou comparação: a quantidade já foi escolhida e ainda dá para mudar.
    private var isChoosingFavorites: Bool {
        switch phase {
        case .secondPass, .comparing: true
        default: false
        }
    }

    /// Opções "escondidas" da escolha, no mesmo lugar do menu de dentro do catálogo:
    /// voltar a ver todas as escolhidas (na comparação 1 contra 1) e mudar quantas fotos ficam,
    /// para a pessoa não ficar presa a um número que não quer mais.
    private var choiceMenu: some View{
        Menu{
            if case .comparing = phase, picks.count > 1, comparisonFocus != nil {
                Button("Compare with others", systemImage: "square.grid.2x2"){
                    withAnimation(.smooth(duration: 0.4)){ comparisonFocus = nil }
                }
            }
            Picker(selection: Binding(get: { target }, set: changeTarget)){
                ForEach(targetOptions, id: \.self){ count in
                    Text("\(count) photos").tag(count)
                }
            } label: {
                Label("Photos to choose", systemImage: "photo.stack")
            }
            .pickerStyle(.menu)
        } label: {
            MoreMenuLabel()
        }
    }

    /// As mesmas opções da pergunta de quantidade. Cada uma precisa de mais fotos em jogo do que o
    /// número pedido (senão não sobra o que escolher); a atual sempre aparece, marcada.
    private var targetOptions: [Int] {
        ChoiceCountPicker.options.filter { $0 < catalogo.photosInPlay || $0 == target }
    }

    // MARK: Swipe

    private var swipeScreen: some View{
        // O tamanho da carta sai do espaço que sobra na tela, não do modelo do iPhone.
        GeometryReader{ geo in
            let layout = CardLayout(container: geo.size, headerHeight: headerHeight)
            VStack(spacing: layout.spacing){
                passHeader
                if layout.isWide {
                    // Tela deitada: botões dos lados, a carta usa a altura inteira; o desfazer embaixo do ✗.
                    HStack(spacing: layout.spacing * 2){
                        VStack(spacing: layout.spacing * 2){
                            decisionButton(keep: false, size: layout.button)
                            undoButton(size: layout.button)
                        }
                        cardArea(layout: layout, containerWidth: geo.size.width)
                        decisionButton(keep: true, size: layout.button)
                    }
                } else {
                    cardArea(layout: layout, containerWidth: geo.size.width)
                    HStack(spacing: layout.button * 0.32){
                        decisionButton(keep: false, size: layout.button)
                        undoButton(size: layout.button)
                        decisionButton(keep: true, size: layout.button)
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    /// A dica do cabeçalho está à mostra: só na segunda passada com escolhida no canto (antes disso
    /// não há o que esconder) e com a pessoa parada.
    private var showsPassHint: Bool {
        phase == .secondPass && !picks.isEmpty && (hintsVisible || voiceOver)
    }

    /// Altura do cabeçalho: só o título, ou título e dica. A carta fica com o resto, então ela
    /// cresce quando a dica some e encolhe quando aparece (com a animação da dica).
    private var headerHeight: CGFloat {
        showsPassHint ? titleLineHeight + 2 + hintLineHeight : titleLineHeight
    }

    private var passHeader: some View{
        VStack(spacing: 2){
            if phase == .secondPass {
                Text("Pick your \(target) favorites")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                // No singular até haver mais de uma escolhida.
                if showsPassHint {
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
        .frame(height: headerHeight)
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
                .onGeometryChange(for: CGRect.self){ $0.frame(in: .global) } action: { cardFrame = $0 }
                // Ampliar a foto do topo. Fica fora da carta (o arraste da carta não engole o toque)
                // e some enquanto o dedo está nela.
                .overlay(alignment: .bottomTrailing){
                    if let top = queue.first, !isTouchingCard, !isPileOpen {
                        zoomButton{ zoomCard(top, buttonSize: layout.button) }
                            .padding(10)
                            .transition(.opacity)
                    }
                }
                // As escolhidas ficam num bolo no canto da carta durante a segunda passada.
                // Segurando a carta, elas recolhem para o canto (somem, encolhem e desfocam) em vez de sumir de uma vez.
                // Segurando o bolo, ele abre: as escolhidas vão para a direita em fila e a carta escurece atrás.
                if phase == .secondPass && !picks.isEmpty {
                    RoundedRectangle(cornerRadius: layout.card.width * 0.04, style: .continuous)
                        .fill(.black.opacity(isPileOpen ? 0.55 : 0))
                        .frame(width: layout.card.width, height: layout.card.height)
                        .allowsHitTesting(false)
                    PicksPile(picks: picks,
                              pileWidth: layout.card.width * 0.17,
                              rowWidth: layout.card.width - 20,
                              namespace: picksNamespace,
                              onOpenChange: { isPileOpen = $0 },
                              onRelease: compareCurrent)
                        .padding(10)
                        .opacity(isTouchingCard ? 0 : 1)
                        .scaleEffect(isTouchingCard ? 0.7 : 1, anchor: .topLeading)
                        .blur(radius: isTouchingCard ? 8 : 0)
                        .transition(.opacity)
                        .allowsHitTesting(!isTouchingCard)
                }
            }
            .animation(.smooth(duration: 0.35), value: isTouchingCard)
            .animation(.spring(response: 0.45, dampingFraction: 0.8), value: isPileOpen)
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
                             entrance: returning?.id == photo.id ? returning?.keep : nil,
                             onTouchChanged: { isTouchingCard = $0 },
                             onDecide: { keep in
                                 if keep { keepCount += 1 } else { nopeCount += 1 }
                                 decided += 1
                                 cardsLeaving += 1
                                 returning = nil
                             },
                             onDoubleTap: { zoomCard(photo, buttonSize: layout.button) }){ keep in
            buttonSwipe = nil
            cardsLeaving = max(cardsLeaving - 1, 0)
            decide(photo, keep: keep)
        }
        .id(round) // o ForEach já separa por foto; aqui só zera a carta quando a passada muda
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Photo \(position + 1) of \(total)")
        .accessibilityAddTraits(.isImage)
        .accessibilityHint("Swipe right to keep, left to discard, or use the buttons below")
        .accessibilityAction(named: "Keep"){ buttonSwipe = true }
        .accessibilityAction(named: "Nope"){ buttonSwipe = false }
        .accessibilityAction(named: "Zoom in"){ zoomCard(photo, buttonSize: layout.button) }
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

    /// ✗ ou ✓ da tela cheia: igual aos da tela de escolha.
    private func zoomDecisionButton(keep: Bool, size: CGFloat, action: @escaping () -> Void) -> some View{
        Button(action: action){
            Image(systemName: keep ? "checkmark" : "xmark")
                .font(.system(size: size * 0.4, weight: .bold))
                .frame(width: size * 0.7, height: size * 0.7)
        }
        .modifier(DecisionButtonStyle(tint: keep ? .greenTag : .redTag))
        .accessibilityLabel(keep ? "Keep" : "Nope")
        .accessibilityHint(keep ? "Keeps this photo" : "Discards this photo")
    }

    /// Botão redondo de ampliar, por cima da foto.
    private func zoomButton(action: @escaping () -> Void) -> some View{
        Button(action: action){
            Image(systemName: "arrow.up.left.and.arrow.down.right")
                .font(.subheadline.weight(.semibold))
                .frame(width: 22, height: 22)
        }
        .modifier(UndoButtonStyle())
        .accessibilityLabel("Zoom in")
        .accessibilityHint("Opens the photo in full screen to zoom in")
    }

    // MARK: Resumo

    private var summary: some View{
        GeometryReader{ geo in
            ScrollView{
                VStack(spacing: 20){
                    VStack(spacing: 8){
                        // Brilhos que "estouram" um a um quando o resumo chega: comemora sem repetir
                        // o ✓ dos botões de decisão.
                        Image(systemName: "sparkles")
                            .font(.system(size: 44, weight: .semibold))
                            .foregroundStyle(.tint)
                            .symbolEffect(.bounce.up.byLayer, value: celebrate)
                            .accessibilityHidden(true)
                            .task{
                                // Espera as miniaturas terminarem de voar até o lugar delas.
                                guard (try? await Task.sleep(for: .milliseconds(400))) != nil else { return }
                                celebrate += 1
                            }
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
                    HStack(spacing: 12){
                        // Apaga todas as marcações e não dá para desfazer: pede confirmação, como o
                        // "Escolher de novo" do menu do catálogo.
                        Button("Start over"){ showingStartOverConfirmation = true }
                            .confirmationDialog("Start choosing again?",
                                                isPresented: $showingStartOverConfirmation,
                                                titleVisibility: .visible){
                                Button("Clear choices", role: .destructive, action: startOver)
                            } message: {
                                Text("All ✓ and ✗ marks will be removed. The photos stay in the catalog.")
                            }
                        if !picks.isEmpty { exportMenu }
                    }
                    .buttonStyle(.bordered)
                    if !discardedIDs.isEmpty {
                        deleteDiscardedButton
                    }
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
        .modifier(PhotoNoticeOverlay(exporter: exporter))
    }

    /// Descartadas (✗) que ainda estão na galeria.
    private var discardedIDs: [String] {
        let ids = catalogo.sortedPhotos.filter { $0.isKept == false }.map(\.assetID)
        let missing = PhotoLibrary.missingIDs(in: ids)
        return ids.filter { !missing.contains($0) }
    }

    /// Fim da triagem: as descartadas podem sair da galeria (vão para os Apagados do Fotos).
    private var deleteDiscardedButton: some View{
        Button(role: .destructive){
            discardedToDelete = discardedIDs
        } label: {
            Label("Delete discarded photos", systemImage: "trash.slash")
                .font(.subheadline)
        }
        .disabled(exporter.isBusy)
        // As fotos apagadas saem do contexto: o "Desfazer" não pode mais trazê-las de volta.
        .deleteFromLibraryDialog($discardedToDelete, exporter: exporter){ undoStack = [] }
    }

    /// Leva a escolha inteira para fora do app: Instagram, editores, álbum ou favoritas no Fotos.
    private var exportMenu: some View{
        Menu{
            ExportButtons(assetIDs: picks.map(\.assetID), exporter: exporter, album: catalogo)
        } label: {
            Label("Export", systemImage: "square.and.arrow.up")
        }
        .disabled(exporter.isBusy)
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
                            .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 14, style: .continuous))
                            // Segurar a foto: ver no catálogo ou levar só ela para fora do app.
                            .contextMenu{
                                Button("Show in catalog", systemImage: "photo.on.rectangle"){
                                    reveal(pick)
                                }
                                Divider()
                                ExportButtons(assetIDs: [pick.assetID], exporter: exporter, subject: .plain)
                            } preview: {
                                PhotoPreview(assetID: pick.assetID)
                            }
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(picks.count > 1 ? "Chosen photos" : "Chosen photo")
        .accessibilityValue("\(picks.count) photos")
        .accessibilityActions{
            ForEach(Array(picks.enumerated()), id: \.element.id){ index, pick in
                Button("Show photo \(index + 1) in catalog"){ reveal(pick) }
            }
        }
    }

    // MARK: Resumo: ver no catálogo

    /// Volta para o catálogo, que rola até a foto e a destaca.
    private func reveal(_ pick: Photo){
        onReveal([pick.assetID])
        dismiss()
    }
}

// MARK: - Fluxo

private extension ChoosingView{
    /// Guarda como a escolha está antes de decidir `photo`, para o "Desfazer".
    /// Chamar com a foto ainda na fila.
    func recordUndo(_ photo: Photo, keep: Bool){
        let affected = [photo] + picks.filter { $0 != photo }
        // Decididas antes desta = as que já saíram da fila. Não usa `decided`: ele já contou esta
        // e, num swipe rápido, também a carta seguinte, que ainda está saindo da tela.
        let decidedBefore = max(total - queue.count, 0)
        undoStack.append(UndoStep(photo: photo, keep: keep, phase: phase, picks: picks, total: total,
                                  decided: decidedBefore,
                                  marks: affected.map { (photo: $0, isKept: $0.isKept) },
                                  choiceTarget: catalogo.choiceTarget,
                                  isChoiceFinished: catalogo.isChoiceFinished))
    }

    /// Volta a última decisão: a foto volta para o topo da pilha (entrando pelo lado por onde saiu),
    /// com o ✓/✗, as escolhidas do canto e o progresso de antes. Funciona também depois que a
    /// decisão já levou para a pergunta, para a comparação ou para o resumo.
    func undo(){
        guard canUndo, let step = undoStack.popLast() else { return }
        for mark in step.marks { mark.photo.isKept = mark.isKept }
        catalogo.choiceTarget = step.choiceTarget
        catalogo.isChoiceFinished = step.isChoiceFinished
        save()
        comparisonFocus = nil
        isPileOpen = false
        returning = (step.photo.id, step.keep)
        withAnimation(.snappy){
            picks = step.picks
            queue.removeAll { $0 == step.photo }
            queue.insert(step.photo, at: 0)
            total = step.total
            decided = step.decided
            phase = step.phase
        }
        undoCount += 1
        AccessibilityNotification.Announcement(String(localized: "Photo brought back")).post()
    }

    /// Primeira passada: todas as fotos que ainda não têm decisão.
    func startFirstPass(){
        undoStack = []
        round += 1
        queue = catalogo.undecidedPhotos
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
        let kept = catalogo.keptPhotos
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
        undoStack = []
        let kept = catalogo.keptPhotos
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
        guard phase == .firstPass || phase == .secondPass else { return }
        recordUndo(photo, keep: keep)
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

    /// Muda quantas fotos ficam no meio da segunda passada (ou da comparação).
    /// - Menos vagas: as escolhidas que sobram voltam para o começo da fila, para serem decididas
    ///   de novo (nada se perde sem a pessoa decidir).
    /// - Mais vagas: a foto que estava sendo comparada entra direto, já que ela tinha sido mantida.
    /// Se todas as fotos que restam cabem nas vagas, não há mais o que escolher: vai ao resultado.
    func changeTarget(_ newTarget: Int){
        guard newTarget != target else { return }
        undoStack = [] // a fila é remontada: as decisões anteriores não voltam mais do mesmo jeito
        target = newTarget
        catalogo.choiceTarget = newTarget
        save()

        var backToQueue: [Photo] = []
        if picks.count > newTarget {
            backToQueue = Array(picks[newTarget...])
            picks.removeLast(picks.count - newTarget)
        }
        if case .comparing(let candidate) = phase {
            if picks.count < newTarget {
                picks.append(candidate)
            } else {
                backToQueue.append(candidate)
            }
        }
        comparisonFocus = nil
        if !backToQueue.isEmpty {
            round += 1 // fotos que voltam ganham carta nova (a antiga já tinha saído da tela)
            queue.insert(contentsOf: backToQueue, at: 0)
            decided = max(decided - backToQueue.count, 0)
        }
        if picks.count + queue.count <= newTarget {
            picks += queue
            queue = []
            finish()
        } else {
            phase = .secondPass
        }
    }

    /// Soltou o dedo em cima de uma escolhida do bolo aberto: compara ela com a foto atual da carta.
    /// O resultado é o mesmo da comparação normal: a escolhida fica (a atual sai com ✗) ou a atual
    /// entra no lugar dela.
    func compareCurrent(with pick: Photo){
        guard let current = queue.first else { return }
        recordUndo(current, keep: true)
        queue.removeFirst()
        decided += 1
        comparisonFocus = pick
        phase = .comparing(current)
    }

    /// Resultado da comparação: `removed` sai; se não for a nova, a nova entra no lugar dela.
    func resolve(candidate: Photo, removed: Photo){
        comparisonFocus = nil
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

/// Botão redondo neutro (desfazer, ampliar): vidro no iOS 26, cinza preenchido antes.
private struct UndoButtonStyle: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.buttonStyle(.glass).buttonBorderShape(.circle)
        } else {
            content.buttonStyle(.bordered).buttonBorderShape(.circle).tint(.secondary)
        }
    }
}

// MARK: - Layout

/// Divide o espaço disponível entre o título da passada, a carta, o progresso e os botões.
/// A carta mantém sempre a mesma proporção e ocupa o máximo que couber.
private struct CardLayout {
    /// Largura / altura da carta (≈ a proporção original no iPhone 16).
    static let aspect: CGFloat = 0.72
    /// A carta pode ficar mais alta que a proporção normal (até esta), para ocupar a altura que
    /// sobra quando as dicas somem. A foto aparece inteira sobre o fundo desfocado de qualquer jeito.
    static let tallestAspect: CGFloat = 0.62
    static let progressHeight: CGFloat = 30

    let card: CGSize
    let button: CGFloat
    let spacing: CGFloat
    /// Mais largo que alto (iPhone deitado): botões vão para os lados da carta.
    let isWide: Bool

    init(container: CGSize, headerHeight: CGFloat) {
        spacing = max(8, container.height * 0.015)
        // Botões crescem com a tela, mas nunca menores que o alvo de toque mínimo (44 pt).
        button = min(max(min(container.width, container.height) * 0.16, 52), 72)
        isWide = container.width > container.height
        let fixed = headerHeight + Self.progressHeight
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
        // Largura limitada pela tela: a altura usa o que sobrar, até a proporção mais alta.
        let height = max(min(availableHeight, width / Self.tallestAspect), width / Self.aspect)
        card = CGSize(width: width, height: height)
    }
}
