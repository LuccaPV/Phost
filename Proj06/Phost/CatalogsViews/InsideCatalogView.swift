//
//  InsideCatalogView.swift
//  Phost
//
//  Created by Lucca Pivoto on 30/07/25.
//

import SwiftUI
import PhotosUI
import SwiftData

///Struct encarregada da representação vizual da parte interna do catalogo
struct InsideCatalogView: View{
    @Environment(\.modelContext) private var context
    let catalogo: CatalogModel
    /// Catálogo recém-criado: abre a galeria sozinho para a pessoa já escolher as fotos.
    var opensPickerOnAppear = false

    @State private var photosPickerItems: [PhotosPickerItem] = []
    /// Galeria aberta sem tocar no "+" (catálogo recém-criado).
    @State private var showingPicker = false
    @State private var didOpenPicker = false
    /// `nil` enquanto ainda não sabemos se o app pode ler a galeria.
    @State private var libraryAccess: Bool? = nil
    @State private var showingEdit = false
    @State private var showingDeleteConfirmation = false
    @State private var showingResetConfirmation = false
    /// Marcado quando o usuário confirma a exclusão; o catálogo só é apagado depois que a tela some.
    @State private var isDeleting = false
    @Environment(\.dismiss) private var dismiss

    /// Proporção (altura ÷ largura) de cada foto, lida da galeria. Monta a grade estilo Pinterest.
    @State private var ratios: [String: CGFloat] = [:]
    /// Largura disponível para a grade: decide quantas colunas cabem.
    @State private var gridWidth: CGFloat = 0

    /// Compartilhar e salvar cópias das fotos, com o aviso na cápsula do topo.
    @State private var exporter = PhotoExporter()

    /// Fotos pedidas pelo resumo da escolha ("Visualizar no catálogo"), a destacar ao voltar.
    @State private var revealRequest: [String] = []
    /// Fotos em destaque agora: ficam com borda e as outras apagam por um instante.
    @State private var spotlight: Set<String> = []
    /// Faz a foto em destaque tremer (e o celular vibrar junto).
    @State private var wiggle = 0
    /// Cada batida da vibração que acompanha a tremida.
    @State private var hapticPulse = 0

    /// Modo "Selecionar" (pelo menu "…"): toques marcam fotos para mover ou tirar várias de uma vez.
    @State private var isSelecting = false
    /// Fotos marcadas no modo "Selecionar" (pelo `assetID`).
    @State private var selection: Set<String> = []
    @State private var showingRemoveSelectedConfirmation = false
    /// Fotos abertas em tela cheia: as da grade (tocando numa foto) ou as selecionadas.
    @State private var viewer: ViewerRequest?
    /// Foto na tela cheia agora. O cartão dela some da grade enquanto ela está aberta (a foto
    /// "saiu" dele), e a grade rola até ela quando a pessoa passa de foto.
    @State private var viewerCurrentID: String?
    /// Onde cada cartão está na tela: a foto voa dali e volta para lá.
    @State private var tileFrames = PhotoFrames()
    /// Quais fotos a grade mostra (todas, escolhidas ou descartadas).
    @State private var filter: GridFilter = .all
    /// Sobe a cada decisão mudada à mão: dispara a vibração.
    @State private var markCount = 0
    /// Fotos de outro catálogo sendo arrastadas por cima desta tela.
    @State private var isDropTargeted = false
    /// Fotos do catálogo que a galeria não devolve mais (apagadas, ou fora do acesso limitado).
    @State private var missingIDs: Set<String> = []
    /// Descartadas esperando a confirmação para sair da galeria.
    @State private var discardedToDelete: [String] = []
    /// Sobe quando a pessoa libera mais fotos: os cartões tentam carregar de novo.
    @State private var libraryVersion = 0
    @Environment(\.scenePhase) private var scenePhase

    private static let gridSpacing: CGFloat = 10
    private static let tileCorner: CGFloat = 14
    /// Fotos descartadas (✗) ficam apagadas na grade; as escolhidas, inteiras.
    private static let discardedOpacity: Double = 0.35

    var body: some View{
        Group{
            if catalogo.photos.isEmpty {
                noImages
            } else {
                switch libraryAccess {
                case .none: ProgressView().frame(maxHeight: .infinity)
                case .some(true): hasImages
                case .some(false): noAccess
                }
            }
        }
        .navigationTitle(isSelecting ? selectionTitle : Text(catalogo.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(content:{
            if isSelecting {
                selectionToolbar
            } else {
                catalogToolbar
            }
        })
        .modifier(SelectionHint(isShown: isSelecting))
        // Tela cheia só para ver e exportar; mudar a decisão fica no menu de segurar a foto.
        // A apresentação do sistema é instantânea e transparente: a animação é a da própria tela cheia.
        .fullScreenCover(item: $viewer){ request in
            PhotoLightbox(assetIDs: request.assetIDs, startIndex: request.start,
                          sourceFrame: { [tileFrames] in tileFrames.frames[$0] },
                          sourceCornerRadius: Self.tileCorner,
                          onCurrentChange: { viewerCurrentID = $0 },
                          onClosed: {
                              presentWithoutAnimation{ viewer = nil }
                              viewerCurrentID = nil
                          })
            .presentationBackground(.clear)
        }
        .photosPicker(isPresented: $showingPicker, selection: $photosPickerItems,
                      matching: .images, photoLibrary: .shared())
        .sensoryFeedback(.selection, trigger: markCount)
        // Sem nenhuma decisão (escolha recomeçada), o filtro some e a grade volta a mostrar tudo.
        .onChange(of: catalogo.hasChoices){ _, has in if !has { filter = .all } }
        .onChange(of: photosPickerItems){
            addPickedPhotos()
        }
        // Fotos arrastadas de outro catálogo (segurando com um dedo e navegando até aqui com o outro).
        .onDrop(of: [PhotoTransfer.type], delegate: PhotoDropDelegate(
            target: catalogo,
            context: context,
            onTargeted: { isDropTargeted = $0 },
            onDrop: { moved in
                if moved > 0 { exporter.notice = .movedHere(moved) }
            }))
        .overlay{
            if isDropTargeted {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(Color.highlight, lineWidth: 4)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.2), value: isDropTargeted)
        // Fotos que saíram (movidas para outro catálogo ou removidas) deixam de estar selecionadas.
        .onChange(of: catalogo.photos.map(\.assetID)){ _, ids in
            selection.formIntersection(ids)
            if ids.isEmpty { stopSelecting() }
        }
        .modifier(PhotoNoticeOverlay(exporter: exporter))
        .sheet(isPresented: $showingEdit){
            NavigationStack{
                SheetCatalogView(editing: catalogo)
            }
        }
        // Apaga só depois de sair da tela, para ela não tentar desenhar um catálogo que não existe mais.
        .onDisappear{
            guard isDeleting else { return }
            catalogo.delete(from: context)
            save()
        }
        // Só pede permissão quando há fotos para mostrar; roda de novo quando a primeira foto entra.
        .task(id: catalogo.photos.isEmpty){
            guard !catalogo.photos.isEmpty else { return }
            libraryAccess = await PhotoLibrary.requestAccess()
        }
        // Catálogo recém-criado e vazio: a galeria abre sozinha, uma vez, depois da tela entrar.
        .task{
            guard opensPickerOnAppear, !didOpenPicker, catalogo.photos.isEmpty else { return }
            didOpenPicker = true
            guard (try? await Task.sleep(for: .milliseconds(450))) != nil else { return }
            showingPicker = true
        }
    }

    private var hasImages: some View{
        // Ordena uma vez por redesenho: a grade e a animação usam a mesma lista.
        let ordered = visiblePhotos
        return ScrollViewReader{ proxy in
            ScrollView{
                // Depois da primeira decisão, dá para ver só as escolhidas ou só as descartadas:
                // na grade, uma escolhida e uma ainda sem decisão têm a mesma cara.
                if !missingIDs.isEmpty {
                    missingBanner
                }
                if catalogo.hasChoices {
                    filterPicker
                }
                if ordered.isEmpty {
                    Group{
                        if activeFilter == .chosen {
                            Text("No chosen photos")
                        } else {
                            Text("No discarded photos")
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.top, 48)
                }
                // Grade estilo Pinterest: colunas lado a lado, cada foto no formato dela.
                HStack(alignment: .top, spacing: Self.gridSpacing){
                    ForEach(Array(masonryColumns(ordered).enumerated()), id: \.offset){ _, column in
                        LazyVStack(spacing: Self.gridSpacing){
                            ForEach(column, id: \.photo.id){ item in
                                tile(item)
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)
                // Lê as fotos na ordem da lista (✓ primeiro), não coluna por coluna.
                .accessibilityElement(children: .contain)
                .animation(.snappy, value: ordered.map(\.id))
                // Contagem no fim da grade, como o "1.234 Fotos" do app Fotos.
                if !ordered.isEmpty {
                    Text("\(ordered.count) images")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .padding(.vertical, 12)
                }
            }
            .onGeometryChange(for: CGFloat.self){ $0.size.width } action: { gridWidth = $0 }
            // Passou de foto na tela cheia: a grade acompanha por trás, para a foto voltar
            // para o cartão certo ao fechar. (Ao abrir não rola: o cartão tocado já está na tela.)
            .onChange(of: viewerCurrentID){ old, new in
                if old != nil, let new, viewer != nil { proxy.scrollTo(new, anchor: .center) }
            }
            // Voltando do resumo com "Visualizar no catálogo": rola até as escolhidas e as destaca.
            .task(id: revealRequest){
                guard let first = revealRequest.first else { return }
                // A foto pode estar escondida pelo filtro.
                filter = .all
                // Espera a tela do resumo terminar de sair, para o destaque não acontecer escondido.
                guard (try? await Task.sleep(for: .milliseconds(450))) != nil else { return }
                withAnimation(.smooth(duration: 0.4)){ proxy.scrollTo(first, anchor: .center) }
                withAnimation(.smooth(duration: 0.3)){ spotlight = Set(revealRequest) }
                wiggle += 1
                // Três batidas curtas no ritmo da tremida: a foto e o celular "tremem" juntos.
                for _ in 0..<3 {
                    hapticPulse += 1
                    try? await Task.sleep(for: .milliseconds(90))
                }
                AccessibilityNotification.Announcement(String(localized: "Chosen photo highlighted")).post()
                guard (try? await Task.sleep(for: .seconds(1.2))) != nil else { return }
                withAnimation(.smooth(duration: 0.45)){ spotlight = [] }
                revealRequest = []
            }
        }
        .sensoryFeedback(.impact(weight: .medium, intensity: 0.8), trigger: hapticPulse)
        .environment(\.photoLibraryVersion, libraryVersion)
        // Relê as proporções quando entram ou saem fotos.
        .task(id: catalogo.photos.map(\.assetID)){
            ratios = PhotoLibrary.aspectRatios(for: catalogo.photos.map(\.assetID))
            checkMissing()
        }
        // Voltando de outro app (a pessoa pode ter apagado fotos no Fotos): confere de novo.
        .onChange(of: scenePhase){ _, phase in
            if phase == .active { checkMissing() }
        }
        .animation(.smooth(duration: 0.3), value: missingIDs)
        // Rodapé fixo, sobre o material da barra; a grade rola por baixo dele.
        .safeAreaInset(edge: .bottom){
            // No modo "Selecionar" a barra de baixo é a do sistema (vidro no iOS 26).
            if !isSelecting {
                startButton
                    .transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.25), value: isSelecting)
    }

    /// Botão principal do rodapé.
    private var startButton: some View{
        NavigationLink{
            ChoosingView(catalogo: catalogo){ revealRequest = $0 }
        } label:{
            // Escolha começada: retoma de onde parou. Terminada: leva direto ao resultado.
            Group{
                if catalogo.isChoiceInProgress {
                    Text("Continue choosing")
                } else if catalogo.hasUndecided {
                    Text("Start Choosing")
                } else {
                    Text("View previous selection")
                }
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .tint(.highlight)
        .accessibilityHint(catalogo.hasUndecided || catalogo.isChoiceInProgress
            ? Text("Go through the photos one by one and choose which ones to keep")
            : Text("Shows the photos you chose"))
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }

    // MARK: Barra de cima

    @ToolbarContentBuilder private var catalogToolbar: some ToolbarContent{
        ToolbarItem(placement: .topBarTrailing){
            // `photoLibrary: .shared()` faz o picker devolver o `itemIdentifier` (localIdentifier do PHAsset)
            PhotosPicker(selection: $photosPickerItems, matching: .images, photoLibrary: .shared()){
                Label("Add photos", systemImage: "plus")
            }
            .tint(.accentColor)
        }
        ToolbarItem(placement: .topBarTrailing){
            // Ações menos frequentes ficam num menu, como no app Fotos.
            Menu{
                Button("Select", systemImage: "checkmark.circle"){
                    startSelecting()
                }
                .disabled(catalogo.photos.isEmpty)
                Button("Edit catalog", systemImage: "pencil"){
                    showingEdit = true
                }
                Button("Start choosing again", systemImage: "arrow.counterclockwise"){
                    showingResetConfirmation = true
                }
                .disabled(!catalogo.hasChoices)
                // Levar as escolhidas para fora do app: Instagram, editores, ou uma cópia nova na galeria.
                Section{
                    ExportButtons(assetIDs: keptIDs, exporter: exporter, album: catalogo)
                }
                Divider()
                // Terminar a triagem de verdade: as descartadas saem da galeria (vão para os Apagados).
                Button("Delete discarded photos", systemImage: "trash.slash", role: .destructive){
                    discardedToDelete = discardedIDs
                }
                .disabled(discardedIDs.isEmpty || exporter.isBusy)
                Button("Delete catalog", systemImage: "trash", role: .destructive){
                    showingDeleteConfirmation = true
                }
            } label:{
                MoreMenuLabel()
            }
            .deleteFromLibraryDialog($discardedToDelete, exporter: exporter)
            // Presas ao botão "…": no iOS 26 o balão de confirmação sai dele, não do meio da tela.
            .confirmationDialog("Delete “\(catalogo.title)”?",
                                isPresented: $showingDeleteConfirmation,
                                titleVisibility: .visible){
                Button("Delete catalog", role: .destructive){
                    isDeleting = true
                    dismiss()
                }
            } message: {
                Text("The photos stay in your library.")
            }
            .confirmationDialog("Start choosing again?",
                                isPresented: $showingResetConfirmation,
                                titleVisibility: .visible){
                Button("Clear choices", role: .destructive){
                    withAnimation{ catalogo.resetChoices() }
                    save()
                }
            } message: {
                Text("Your picks will be cleared and you'll choose again from all the photos. No photos leave the catalog.")
            }
        }
    }

    // MARK: Selecionar

    /// Como no app Fotos do iOS 26: em cima, selecionar todas e o X para sair; embaixo, numa barra
    /// de vidro, exportar, ver as selecionadas em tela cheia e tirar do catálogo.
    /// O "voltar" continua na barra: com as fotos seguras num dedo, a pessoa volta com o outro
    /// para soltar em outro catálogo.
    @ToolbarContentBuilder private var selectionToolbar: some ToolbarContent{
        ToolbarItem(placement: .topBarTrailing){
            // "Todas" = as que a grade mostra agora (respeita o filtro).
            let visibleIDs = Set(visiblePhotos.map(\.assetID))
            if !visibleIDs.isEmpty && visibleIDs.isSubset(of: selection) {
                Button("Select none"){ selection = [] }
            } else {
                Button("Select all"){ selection = visibleIDs }
            }
        }
        ToolbarItem(placement: .topBarTrailing){
            CloseButton{ stopSelecting() }
        }
        ToolbarItemGroup(placement: .bottomBar){
            Menu{
                ExportButtons(assetIDs: selectedIDs, exporter: exporter, subject: .plain, album: catalogo)
            } label: {
                Label("Export", systemImage: "square.and.arrow.up")
            }
            .disabled(selection.isEmpty || exporter.isBusy)
            // Espaço livre entre cada botão (cada um vira uma cápsula de vidro separada no iOS 26),
            // para não tocar em um querendo tocar no outro.
            Spacer()
            // Escrito por extenso, e não um olho (que lembra "ocultar foto" no app Fotos):
            // o botão precisa se explicar sozinho.
            Button("View selection"){ openViewer(selectedIDs) }
                .disabled(selection.isEmpty)
            Spacer()
            removeSelectedButton
        }
    }

    private var selectionTitle: Text{
        switch selection.count {
        case 0: Text("Select photos")
        case 1: Text("1 selected")
        default: Text("\(selection.count) selected")
        }
    }

    private var removeSelectedButton: some View{
        Button(role: .destructive){
            showingRemoveSelectedConfirmation = true
        } label: {
            Label("Remove selected photos from the catalog", systemImage: "trash")
        }
        .tint(.red)
        .disabled(selection.isEmpty)
        // Presa ao botão: no iOS 26 o balão de confirmação sai dele.
        .confirmationDialog(selection.count == 1 ? Text("Remove 1 photo from the catalog?")
                                                 : Text("Remove \(selection.count) photos from the catalog?"),
                            isPresented: $showingRemoveSelectedConfirmation,
                            titleVisibility: .visible){
            Button("Remove from catalog", role: .destructive){
                removeSelected()
            }
        } message: {
            Text("The photos stay in your library.")
        }
    }

    /// Fotos selecionadas ficam mais claras, com borda e o círculo marcado no canto, como no app Fotos.
    private func selectionMark(isSelected: Bool, shape: RoundedRectangle) -> some View{
        ZStack(alignment: .bottomTrailing){
            shape.fill(Color.white.opacity(isSelected ? 0.3 : 0))
            shape.strokeBorder(Color.highlight, lineWidth: isSelected ? 3 : 0)
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, Color.highlight)
                .font(.title2)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .shadow(color: .black.opacity(0.3), radius: 2)
                .padding(8)
        }
        .animation(.snappy(duration: 0.15), value: isSelected)
        .allowsHitTesting(false)
    }

    // MARK: Arrastar para outro catálogo

    /// Prévia do arrasto: as fotos empilhadas, com a quantidade num selo quando são várias.
    /// O selo fica no canto esquerdo: o direito é onde o iOS mostra o 🚫 quando não dá para soltar.
    private func dragPreview(_ ids: [String]) -> some View{
        let shown = Array(ids.prefix(3).enumerated())
        return ZStack(alignment: .topLeading){
            ZStack{
                ForEach(shown.reversed(), id: \.offset){ index, id in
                    AssetImage(assetID: id, pointSize: CGSize(width: 120, height: 120))
                        .frame(width: 110, height: 110)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay{
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(.white, lineWidth: 2)
                        }
                        .rotationEffect(.degrees(index == 0 ? 0 : (index == 1 ? -7 : 7)))
                        .offset(x: index == 0 ? 0 : (index == 1 ? -6 : 6))
                }
            }
            .padding(10)
            if ids.count > 1 {
                Text(ids.count, format: .number)
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .frame(minWidth: 28, minHeight: 28)
                    .background(Color.highlight, in: Capsule())
            }
        }
    }

    // MARK: Grade estilo Pinterest

    private struct MasonryItem {
        let index: Int
        let photo: Photo
        /// Altura ÷ largura do cartão.
        let ratio: CGFloat
    }

    /// 2 colunas no iPhone em pé; mais quando a tela é larga (iPhone deitado).
    private var columnCount: Int {
        switch gridWidth {
        case ..<600: 2
        case ..<900: 3
        default: 4
        }
    }

    /// Formato do cartão: o da foto, mas sem extremos (de 16:9 deitada até 1:2,2 em pé),
    /// para a grade ficar harmoniosa. Fora disso a foto aparece inteira sobre a cópia desfocada.
    private func tileRatio(for photo: Photo) -> CGFloat {
        min(max(ratios[photo.assetID] ?? 1, 0.56), 2.2)
    }

    /// Distribui as fotos, na ordem da lista, sempre na coluna mais baixa até agora:
    /// as colunas crescem por igual e a ordem (✓ primeiro) continua de cima para baixo.
    private func masonryColumns(_ ordered: [Photo]) -> [[MasonryItem]] {
        var columns = Array(repeating: [MasonryItem](), count: columnCount)
        var heights = Array(repeating: CGFloat.zero, count: columnCount)
        for (index, photo) in ordered.enumerated() {
            let ratio = tileRatio(for: photo)
            var shortest = 0
            for column in heights.indices where heights[column] < heights[shortest] - 0.01 {
                shortest = column
            }
            columns[shortest].append(MasonryItem(index: index, photo: photo, ratio: ratio))
            heights[shortest] += ratio
        }
        return columns
    }

    /// Em partes (foto, menu, VoiceOver): tudo numa expressão só, o compilador não dava conta.
    private func tile(_ item: MasonryItem) -> some View{
        let photo = item.photo
        let shape = RoundedRectangle(cornerRadius: Self.tileCorner, style: .continuous)
        let isSelected = isSelecting && selection.contains(photo.assetID)
        let card = tileCard(item, shape: shape, isSelected: isSelected)
            // Segurar a foto mostra ela ampliada acima do menu, como no app Fotos.
            .contextMenu{
                photoMenu(photo)
            } preview: {
                PhotoPreview(assetID: photo.assetID)
            }
            .contentShape(.contextMenuPreview, shape)
        return tileAccessibility(card, item: item, isSelected: isSelected)
    }

    private func tileCard(_ item: MasonryItem, shape: RoundedRectangle, isSelected: Bool) -> some View{
        let photo = item.photo
        return AssetImage(assetID: photo.assetID, pointSize: CGSize(width: 220, height: 220 * item.ratio), mode: .fitOverBlur)
            .aspectRatio(1 / item.ratio, contentMode: .fit)
            .clipShape(shape)
            // Guarda onde o cartão está: a foto em tela cheia sai daqui e volta para cá.
            .onGeometryChange(for: CGRect.self){ $0.frame(in: .global) } action: { [tileFrames] frame in
                tileFrames.frames[photo.assetID] = frame
            }
            // Enquanto a foto está em tela cheia, o cartão fica vazio (ela "saiu" dele).
            .opacity(viewerCurrentID == photo.assetID ? 0 : 1)
            // Contorno bem leve: fotos claras (prints, céu) não se misturam com o fundo branco.
            .overlay{ shape.strokeBorder(Color.primary.opacity(0.08), lineWidth: 1) }
            // Sem selo: a foto descartada fica apagada e a escolhida (ou ainda não decidida) inteira.
            .opacity(photo.isKept == false ? Self.discardedOpacity : 1)
            .animation(.smooth(duration: 0.3), value: photo.isKept)
            .overlay{
                if isSelecting {
                    selectionMark(isSelected: isSelected, shape: shape)
                }
            }
            // Destaque pedido pelo resumo: a foto ganha borda, cresce e treme; as outras apagam.
            .modifier(Spotlight(isOn: spotlight.contains(photo.assetID),
                                isDimmed: !spotlight.isEmpty && !spotlight.contains(photo.assetID),
                                shape: shape,
                                wiggle: wiggle))
            .id(photo.assetID)
            // O toque vale só para o cartão da foto.
            .contentShape(shape)
            .onTapGesture{
                if isSelecting { toggleSelection(photo) } else { openViewer(photo) }
            }
            // Só as fotos selecionadas (modo "Selecionar") podem ser arrastadas para outro catálogo,
            // navegando com o outro dedo. Fora disso, segurar a foto só abre o menu dela.
            .modifier(DragSelected(isEnabled: isSelected){
                PhotoTransfer.provider(from: catalogo, assetIDs: selectedIDs)
            } preview: {
                dragPreview(selectedIDs)
            })
    }

    @ViewBuilder private func photoMenu(_ photo: Photo) -> some View{
        ExportButtons(assetIDs: [photo.assetID], exporter: exporter, subject: .plain)
        // Mudar a decisão desta foto sem recomeçar a escolha.
        Section{
            if photo.isKept != true {
                Button("Keep", systemImage: "checkmark.circle"){ mark(photo, keep: true) }
            }
            if photo.isKept != false {
                Button("Discard", systemImage: "xmark.circle"){ mark(photo, keep: false) }
            }
        }
        Divider()
        Button("Remove from catalog", systemImage: "trash", role: .destructive){
            remove(photo)
        }
    }

    private func tileAccessibility(_ card: some View, item: MasonryItem, isSelected: Bool) -> some View{
        let photo = item.photo
        return card
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Photo \(item.index + 1)")
            .accessibilityValue(status(of: photo))
            .accessibilityAddTraits([.isImage, .isButton])
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityHint(isSelecting ? Text(verbatim: "") : Text("Opens the photo in full screen"))
            .accessibilityAction{
                if isSelecting { toggleSelection(photo) } else { openViewer(photo) }
            }
            .accessibilityAction(named: "Keep"){ mark(photo, keep: true) }
            .accessibilityAction(named: "Discard"){ mark(photo, keep: false) }
            .accessibilityAction(named: "Share"){
                exporter.share([photo.assetID])
            }
            .accessibilityAction(named: "Save a copy to your library"){
                exporter.saveCopies([photo.assetID])
            }
            .accessibilityAction(named: "Remove from catalog"){
                remove(photo)
            }
            // Quanto antes na lista, mais cedo o VoiceOver lê.
            .accessibilitySortPriority(Double(catalogo.photos.count - item.index))
    }

    /// Estado vazio no padrão do sistema, já com o atalho para adicionar fotos.
    private var noImages: some View{
        ContentUnavailableView{
            Label("No photos yet", systemImage: "photo.on.rectangle.angled")
        } description: {
            Text("When you have photos in this catalog they will be displayed here")
        } actions: {
            PhotosPicker(selection: $photosPickerItems, matching: .images, photoLibrary: .shared()){
                Text("Add photos")
            }
            .buttonStyle(.borderedProminent)
            .tint(.highlight)
        }
    }

    private var noAccess: some View{
        ContentUnavailableView{
            Label("No access to your photos", systemImage: "photo.badge.exclamationmark")
        } description: {
            Text("Phost shows the photos straight from your library. Allow access in Settings to see this catalog.")
        } actions: {
            Button("Open Settings"){
                if let url = URL(string: UIApplication.openSettingsURLString){
                    UIApplication.shared.open(url)
                }
            }
        }
    }
}

private extension InsideCatalogView{
    /// Salva só a referência (localIdentifier) das fotos escolhidas, ignorando as que já estão no catálogo.
    func addPickedPhotos(){
        guard !photosPickerItems.isEmpty else { return }
        // Pede a permissão de notificação quando ela faz sentido: o lembrete é sobre fotos ainda
        // sem escolher. Antes era logo ao criar o catálogo, e o pedido caía em cima da galeria,
        // que agora abre sozinha nessa hora. O sistema só pergunta uma vez.
        if catalogo.photos.isEmpty { Reminder.requestPermission() }
        var existing = Set(catalogo.photos.map(\.assetID))
        for id in photosPickerItems.compactMap(\.itemIdentifier) where existing.insert(id).inserted {
            catalogo.photos.append(Photo(assetID: id))
        }
        photosPickerItems = []
        save()
    }

    /// O filtro só vale quando já há decisões (antes disso ele nem aparece).
    var activeFilter: GridFilter{
        catalogo.hasChoices ? filter : .all
    }

    /// As fotos que a grade mostra, na ordem dela (✓ primeiro).
    var visiblePhotos: [Photo]{
        let filter = activeFilter
        return catalogo.photosKeptFirst.filter(filter.includes)
    }

    var filterPicker: some View{
        Picker(selection: $filter){
            ForEach(GridFilter.allCases, id: \.self){ option in
                Text(option.title).tag(option)
            }
        } label: {
            Text("Show")
        }
        .pickerStyle(.segmented)
        .padding(.horizontal, 12)
        .padding(.top, 8)
    }

    /// Abre a foto tocada em tela cheia; passando para o lado, vêm as outras da grade, na mesma ordem.
    func openViewer(_ photo: Photo){
        let ids = visiblePhotos.map(\.assetID)
        openViewer(ids, start: ids.firstIndex(of: photo.assetID) ?? 0)
    }

    func openViewer(_ ids: [String], start: Int = 0){
        guard ids.indices.contains(start), viewer == nil else { return }
        viewerCurrentID = nil
        presentWithoutAnimation{ viewer = ViewerRequest(assetIDs: ids, start: start) }
    }

    /// Muda a decisão de uma foto à mão (menu da foto ou tela cheia), sem recomeçar a escolha.
    /// Se a escolha já tinha terminado, o resultado passa a ser as fotos marcadas agora.
    func mark(_ photo: Photo, keep: Bool){
        guard photo.isKept != keep else { return }
        withAnimation(.snappy){ photo.isKept = keep }
        save()
        markCount += 1
        AccessibilityNotification.Announcement(keep ? String(localized: "Marked as kept")
                                                    : String(localized: "Marked as discarded")).post()
    }

    /// Descartadas (✗) que ainda estão na galeria.
    var discardedIDs: [String]{
        catalogo.sortedPhotos.filter { $0.isKept == false && !missingIDs.contains($0.assetID) }.map(\.assetID)
    }

    /// Procura fotos que sumiram da galeria. Com acesso total, uma foto que sumiu foi apagada e não
    /// pode mais ser vista nem escolhida: se ainda estava em jogo (sem decisão, ou mantida numa
    /// escolha não terminada), vira descartada, e a escolha não fica esperando por ela. No acesso
    /// limitado ela ainda existe (só não foi liberada): fica como está, e o aviso explica.
    func checkMissing(){
        let missing = PhotoLibrary.missingIDs(in: catalogo.photos.map(\.assetID))
        if missing != missingIDs {
            // Alguma voltou a aparecer (acesso liberado): os cartões tentam carregar de novo.
            if !missing.isSuperset(of: missingIDs) { libraryVersion += 1 }
            missingIDs = missing
        }
        guard !missing.isEmpty, !PhotoLibrary.isLimited else { return }
        var changed = false
        for photo in catalogo.photos where missing.contains(photo.assetID) {
            if photo.isKept == nil || (photo.isKept == true && !catalogo.isChoiceFinished) {
                photo.isKept = false
                changed = true
            }
        }
        if changed { save() }
    }

    /// Tira do catálogo as fotos que a galeria não devolve mais.
    func removeMissing(){
        let removing = catalogo.photos.filter { missingIDs.contains($0.assetID) }
        withAnimation{
            catalogo.photos.removeAll { missingIDs.contains($0.assetID) }
        }
        removing.forEach(context.delete)
        save()
        missingIDs = []
    }

    /// Aviso no topo da grade quando há fotos que não aparecem (o cartão delas mostra um ⚠︎).
    var missingBanner: some View{
        let isLimited = PhotoLibrary.isLimited
        return VStack(alignment: .leading, spacing: 10){
            Label{
                if isLimited {
                    Text("\(missingIDs.count) photos aren't shared with Phost")
                } else {
                    Text("\(missingIDs.count) photos are no longer in your library")
                }
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
            .font(.subheadline.weight(.semibold))
            HStack(spacing: 8){
                if isLimited {
                    Button("Choose photos"){
                        PhotoLibrary.presentLimitedPicker{
                            libraryVersion += 1
                            ratios = PhotoLibrary.aspectRatios(for: catalogo.photos.map(\.assetID))
                            checkMissing()
                        }
                    }
                        .buttonStyle(.borderedProminent)
                        .tint(.highlight)
                }
                Button("Remove from catalog", role: .destructive, action: removeMissing)
                    .buttonStyle(.bordered)
            }
            .controlSize(.small)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    /// IDs das fotos escolhidas (✓), na ordem em que entraram no catálogo.
    var keptIDs: [String]{
        catalogo.keptPhotos.map(\.assetID)
    }

    /// As fotos selecionadas, na ordem da grade: vão todas juntas no arrasto.
    var selectedIDs: [String]{
        catalogo.photosKeptFirst.map(\.assetID).filter(selection.contains)
    }

    func startSelecting(){
        selection = []
        isSelecting = true
    }

    func stopSelecting(){
        isSelecting = false
        selection = []
    }

    func toggleSelection(_ photo: Photo){
        if selection.remove(photo.assetID) == nil { selection.insert(photo.assetID) }
    }

    /// Tira as fotos selecionadas do catálogo. Elas continuam na galeria.
    func removeSelected(){
        let removing = catalogo.photos.filter { selection.contains($0.assetID) }
        withAnimation{
            catalogo.photos.removeAll { selection.contains($0.assetID) }
        }
        removing.forEach(context.delete)
        save()
        stopSelecting()
    }

    /// Tira a foto do catálogo. A foto continua na galeria.
    func remove(_ photo: Photo){
        catalogo.photos.removeAll { $0 == photo }
        context.delete(photo)
        save()
    }

    /// Texto do VoiceOver para a decisão do swipe. `LocalizedStringKey` para ser traduzido.
    func status(of photo: Photo) -> LocalizedStringKey{
        switch photo.isKept {
        case true?: "Kept"
        case false?: "Discarded"
        case nil: "Not chosen yet"
        }
    }

    func save(){
        do{
            try context.save()
        } catch{
            print("Erro ao salvar as fotos do catálogo: \(error.localizedDescription)")
        }
    }
}

/// Fotos abertas em tela cheia e a primeira a aparecer.
private struct ViewerRequest: Identifiable{
    let id = UUID()
    let assetIDs: [String]
    let start: Int
}

/// Filtro da grade.
private enum GridFilter: Hashable, CaseIterable{
    case all, chosen, discarded

    /// Chaves próprias: "Discarded" sozinho já é o status de uma foto no VoiceOver ("Descartada"),
    /// e aqui o texto é o do plural ("Descartadas").
    var title: LocalizedStringResource{
        switch self {
        case .all: LocalizedStringResource("filter.all", defaultValue: "All")
        case .chosen: LocalizedStringResource("filter.chosen", defaultValue: "Chosen")
        case .discarded: LocalizedStringResource("filter.discarded", defaultValue: "Discarded")
        }
    }

    func includes(_ photo: Photo) -> Bool{
        switch self {
        case .all: true
        case .chosen: photo.isKept == true
        case .discarded: photo.isKept == false
        }
    }
}

/// Liga o arrasto só quando a foto está selecionada.
private struct DragSelected<Preview: View>: ViewModifier{
    let isEnabled: Bool
    let provider: () -> NSItemProvider
    @ViewBuilder let preview: () -> Preview

    func body(content: Content) -> some View{
        if isEnabled {
            content.onDrag(provider, preview: preview)
        } else {
            content
        }
    }
}

/// Destaque de uma foto da grade ("Visualizar no catálogo"): borda, um pouco maior e uma tremida.
/// As fotos fora do destaque ficam apagadas.
private struct Spotlight: ViewModifier{
    let isOn: Bool
    let isDimmed: Bool
    let shape: RoundedRectangle
    let wiggle: Int

    func body(content: Content) -> some View{
        content
            .overlay{
                if isOn {
                    shape.strokeBorder(Color.highlight, lineWidth: 4)
                        .transition(.opacity)
                }
            }
            .scaleEffect(isOn ? 1.04 : 1)
            .keyframeAnimator(initialValue: 0.0, trigger: wiggle){ content, angle in
                content.rotationEffect(.degrees(isOn ? angle : 0))
            } keyframes: { _ in
                KeyframeTrack{
                    CubicKeyframe(-3.5, duration: 0.07)
                    CubicKeyframe(3.5, duration: 0.09)
                    CubicKeyframe(-2.5, duration: 0.09)
                    CubicKeyframe(1.5, duration: 0.09)
                    CubicKeyframe(0, duration: 0.12)
                }
            }
            .opacity(isDimmed ? 0.3 : 1)
    }
}

/// Botão "…" dos menus da barra (catálogo e escolha).
/// O verde fica só no símbolo, "gravado" na imagem (`alwaysOriginal`): a barra do iOS 26 não
/// repinta. Com `.tint` no Menu inteiro, a cor vazava para os itens (e o vermelho dos itens
/// destrutivos virava azul).
struct MoreMenuLabel: View{
    private static let icon: UIImage = {
        let base = UIImage(systemName: "ellipsis.circle") ?? UIImage()
        return base.withTintColor(UIColor(named: "AccentColor") ?? .systemGreen, renderingMode: .alwaysOriginal)
    }()

    var body: some View{
        Label{
            Text("More")
        } icon:{
            Image(uiImage: Self.icon)
        }
    }
}

/// Botão de fechar: o X de vidro do iOS 26 (`role: .close`), ou um X simples antes disso.
struct CloseButton: View{
    let action: () -> Void

    var body: some View{
        if #available(iOS 26, *) {
            Button(role: .close, action: action)
        } else {
            Button("Close", systemImage: "xmark", action: action)
        }
    }
}

/// Dica do modo "Selecionar" (arrastar para outro catálogo). No iOS 26 fica como subtítulo
/// do título, como nas telas do sistema; antes disso, numa linha logo acima da barra de baixo.
private struct SelectionHint: ViewModifier{
    let isShown: Bool
    private var hint: Text { Text("Drag to another catalog") }

    func body(content: Content) -> some View{
        if #available(iOS 26, *) {
            content.navigationSubtitle(isShown ? hint : Text(verbatim: ""))
        } else {
            content.safeAreaInset(edge: .bottom){
                if isShown {
                    hint
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
            }
        }
    }
}
