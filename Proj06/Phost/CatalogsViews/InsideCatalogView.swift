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

    @State private var photosPickerItems: [PhotosPickerItem] = []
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

    /// Preparando as fotos para compartilhar ou salvar (podem vir do iCloud).
    @State private var isExporting = false
    /// Aviso rápido no topo da tela.
    @State private var notice: Notice?

    /// Modo "Selecionar" (pelo menu "…"): toques marcam fotos para mover ou tirar várias de uma vez.
    @State private var isSelecting = false
    /// Fotos marcadas no modo "Selecionar" (pelo `assetID`).
    @State private var selection: Set<String> = []
    @State private var showingRemoveSelectedConfirmation = false
    /// Fotos de outro catálogo sendo arrastadas por cima desta tela.
    @State private var isDropTargeted = false

    private enum Notice: Equatable {
        case saved(Int)
        case failed
        /// Fotos que chegaram de outro catálogo, arrastadas até esta tela.
        case movedHere(Int)

        /// Texto da cápsula, também lido pelo VoiceOver.
        var text: LocalizedStringResource{
            switch self {
            case .saved(let count):
                count == 1 ? "Copy saved to your library" : "Copies saved to your library"
            case .failed:
                "Couldn't export the photos"
            case .movedHere(let count):
                count == 1 ? "Photo moved here" : "\(count) photos moved here"
            }
        }

        var symbol: String{
            switch self {
            case .saved, .movedHere: "checkmark.circle.fill"
            case .failed: "exclamationmark.triangle.fill"
            }
        }
    }

    /// Mostra o aviso e o anuncia para o VoiceOver.
    private func show(_ new: Notice){
        notice = new
        AccessibilityNotification.Announcement(String(localized: new.text)).post()
    }

    /// Ícone do botão "…" já na cor do app (ver o comentário no menu).
    private static let moreIcon: UIImage = {
        let base = UIImage(systemName: "ellipsis.circle") ?? UIImage()
        return base.withTintColor(UIColor(named: "AccentColor") ?? .systemGreen, renderingMode: .alwaysOriginal)
    }()

    private static let gridSpacing: CGFloat = 10
    private static let tileCorner: CGFloat = 14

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
        .onChange(of: photosPickerItems){
            addPickedPhotos()
        }
        // Fotos arrastadas de outro catálogo (segurando com um dedo e navegando até aqui com o outro).
        .onDrop(of: [PhotoTransfer.type], delegate: PhotoDropDelegate(
            target: catalogo,
            context: context,
            onTargeted: { isDropTargeted = $0 },
            onDrop: { moved in
                if moved > 0 { show(.movedHere(moved)) }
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
        .overlay(alignment: .top){ exportStatus }
        .animation(.smooth(duration: 0.3), value: isExporting)
        .animation(.smooth(duration: 0.3), value: notice)
        .sensoryFeedback(trigger: notice){ _, new in
            switch new {
            case .saved?, .movedHere?: .success
            case .failed?: .error
            case nil: nil
            }
        }
        // Some sozinho depois de um tempo. Se outro aviso chegar antes, a contagem recomeça.
        .task(id: notice){
            guard notice != nil, (try? await Task.sleep(for: .seconds(2.5))) != nil else { return }
            notice = nil
        }
        .sheet(isPresented: $showingEdit){
            NavigationStack{
                SheetCatalogView(editing: catalogo)
            }
        }
        // Apaga só depois de sair da tela, para ela não tentar desenhar um catálogo que não existe mais.
        .onDisappear{
            guard isDeleting else { return }
            if let video = catalogo.coverVideoFile { CoverStorage.remove(video) }
            context.delete(catalogo)
            save()
        }
        // Só pede permissão quando há fotos para mostrar; roda de novo quando a primeira foto entra.
        .task(id: catalogo.photos.isEmpty){
            guard !catalogo.photos.isEmpty else { return }
            libraryAccess = await PhotoLibrary.requestAccess()
        }
    }

    private var hasImages: some View{
        ScrollView{
            // Grade estilo Pinterest: colunas lado a lado, cada foto no formato dela.
            HStack(alignment: .top, spacing: Self.gridSpacing){
                ForEach(Array(masonryColumns.enumerated()), id: \.offset){ _, column in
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
            .animation(.snappy, value: catalogo.photosKeptFirst.map(\.id))
            // Contagem no fim da grade, como o "1.234 Fotos" do app Fotos.
            Text("\(catalogo.photos.count) images")
                .font(.subheadline)
                .fontWeight(.semibold)
                .padding(.vertical, 12)
        }
        .onGeometryChange(for: CGFloat.self){ $0.size.width } action: { gridWidth = $0 }
        // Relê as proporções quando entram ou saem fotos.
        .task(id: catalogo.photos.map(\.assetID)){
            ratios = PhotoLibrary.aspectRatios(for: catalogo.photos.map(\.assetID))
        }
        // Rodapé fixo, sobre o material da barra; a grade rola por baixo dele.
        .safeAreaInset(edge: .bottom){
            if isSelecting {
                selectionBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                startButton
                    .transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.25), value: isSelecting)
    }

    /// Botão principal do rodapé.
    private var startButton: some View{
        NavigationLink{
            ChoosingView(catalogo: catalogo)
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
                    let kept = keptIDs
                    Button(kept.count == 1 ? LocalizedStringKey("Share chosen photo") : "Share chosen photos",
                           systemImage: "square.and.arrow.up"){
                        share(kept)
                    }
                    Button(kept.count == 1 ? LocalizedStringKey("Save a copy to your library") : "Save copies to your library",
                           systemImage: "square.and.arrow.down"){
                        saveCopies(kept)
                    }
                }
                .disabled(keptIDs.isEmpty || isExporting)
                Divider()
                Button("Delete catalog", systemImage: "trash", role: .destructive){
                    showingDeleteConfirmation = true
                }
            } label:{
                // O verde fica só no símbolo do botão, "gravado" na imagem (`alwaysOriginal`): a barra do
                // iOS 26 não repinta. Com `.tint` no Menu inteiro, a cor vazava para os itens e a lixeira
                // de "Apagar catálogo" ficava azul em vez de vermelha.
                Label{
                    Text("More")
                } icon:{
                    Image(uiImage: Self.moreIcon)
                }
            }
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
                Text("All ✓ and ✗ marks will be removed. The photos stay in the catalog.")
            }
        }
    }

    // MARK: Selecionar

    /// O "voltar" continua na barra: com as fotos seguras num dedo, a pessoa volta com o outro
    /// para soltar em outro catálogo.
    @ToolbarContentBuilder private var selectionToolbar: some ToolbarContent{
        ToolbarItem(placement: .topBarTrailing){
            Button("Cancel"){ stopSelecting() }
                .tint(.accentColor)
        }
    }

    private var selectionTitle: Text{
        switch selection.count {
        case 0: Text("Select photos")
        case 1: Text("1 selected")
        default: Text("\(selection.count) selected")
        }
    }

    /// Rodapé do modo "Selecionar": a dica de arrastar para mover, selecionar todas e tirar do catálogo.
    private var selectionBar: some View{
        VStack(alignment: .leading, spacing: 4){
            Text("Drag the selected photos to another catalog to move them")
                .font(.footnote)
                .foregroundStyle(.secondary)
            HStack{
                if selection.count == catalogo.photos.count {
                    Button("Select none"){ selection = [] }
                } else {
                    Button("Select all"){ selection = Set(catalogo.photos.map(\.assetID)) }
                }
                Spacer()
                removeSelectedButton
            }
            .tint(.accentColor)
        }
        .padding(.horizontal)
        .padding(.top, 10)
        .padding(.bottom, 4)
        .background(.bar)
    }

    private var removeSelectedButton: some View{
        Button(role: .destructive){
            showingRemoveSelectedConfirmation = true
        } label: {
            Image(systemName: "trash")
                .font(.title3)
                .frame(width: 44, height: 44)
        }
        .tint(.red)
        .disabled(selection.isEmpty)
        .accessibilityLabel("Remove selected photos from the catalog")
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
    private var masonryColumns: [[MasonryItem]] {
        var columns = Array(repeating: [MasonryItem](), count: columnCount)
        var heights = Array(repeating: CGFloat.zero, count: columnCount)
        for (index, photo) in catalogo.photosKeptFirst.enumerated() {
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

    private func tile(_ item: MasonryItem) -> some View{
        let photo = item.photo
        let shape = RoundedRectangle(cornerRadius: Self.tileCorner, style: .continuous)
        let isSelected = isSelecting && selection.contains(photo.assetID)
        return AssetImage(assetID: photo.assetID, pointSize: CGSize(width: 220, height: 220 * item.ratio), mode: .fitOverBlur)
            .aspectRatio(1 / item.ratio, contentMode: .fit)
            .clipShape(shape)
            // Contorno bem leve: fotos claras (prints, céu) não se misturam com o fundo branco.
            .overlay{ shape.strokeBorder(Color.primary.opacity(0.08), lineWidth: 1) }
            .overlay(alignment: .topTrailing){
                if let kept = photo.isKept{
                    Image(systemName: kept ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, kept ? Color.greenTag : Color.redTag)
                        .font(.title3)
                        // Selo em cima da foto: cresce com o texto, mas sem cobrir a imagem.
                        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                        .shadow(color: .black.opacity(0.25), radius: 2)
                        .padding(6)
                }
            }
            .overlay{
                if isSelecting {
                    selectionMark(isSelected: isSelected, shape: shape)
                }
            }
            // O toque vale só para o cartão da foto.
            .contentShape(shape)
            .onTapGesture{
                if isSelecting { toggleSelection(photo) }
            }
            // Só as fotos selecionadas (modo "Selecionar") podem ser arrastadas para outro catálogo,
            // navegando com o outro dedo. Fora disso, segurar a foto só abre o menu dela.
            .modifier(DragSelected(isEnabled: isSelected){
                PhotoTransfer.provider(from: catalogo, assetIDs: selectedIDs)
            } preview: {
                dragPreview(selectedIDs)
            })
            // Segurar a foto mostra ela ampliada acima do menu, como no app Fotos.
            .contextMenu{
                Button("Share", systemImage: "square.and.arrow.up"){
                    share([photo.assetID])
                }
                .disabled(isExporting)
                Button("Save a copy to your library", systemImage: "square.and.arrow.down"){
                    saveCopies([photo.assetID])
                }
                .disabled(isExporting)
                Divider()
                Button("Remove from catalog", systemImage: "trash", role: .destructive){
                    remove(photo)
                }
            } preview: {
                // A prévia abre no formato da foto (a proporção vem da galeria na hora).
                let size = PhotoLibrary.fittedSize(for: photo.assetID, in: CGSize(width: 340, height: 460))
                AssetImage(assetID: photo.assetID, pointSize: size)
                    .frame(width: size.width, height: size.height)
            }
            .contentShape(.contextMenuPreview, shape)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Photo \(item.index + 1)")
            .accessibilityValue(status(of: photo))
            .accessibilityAddTraits(.isImage)
            .accessibilityAddTraits(isSelecting ? .isButton : [])
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityAction{
                if isSelecting { toggleSelection(photo) }
            }
            .accessibilityAction(named: "Share"){
                share([photo.assetID])
            }
            .accessibilityAction(named: "Save a copy to your library"){
                saveCopies([photo.assetID])
            }
            .accessibilityAction(named: "Remove from catalog"){
                remove(photo)
            }
            // Quanto antes na lista, mais cedo o VoiceOver lê.
            .accessibilitySortPriority(Double(catalogo.photos.count - item.index))
    }

    /// Cápsula no topo: "Preparando…" enquanto as fotos carregam, depois o resultado.
    @ViewBuilder private var exportStatus: some View{
        if isExporting || notice != nil {
            Group{
                if isExporting {
                    HStack(spacing: 8){
                        ProgressView()
                        Text("Preparing photos…")
                    }
                } else if let notice {
                    Label{ Text(notice.text) } icon: { Image(systemName: notice.symbol) }
                }
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: Capsule())
            .shadow(color: .black.opacity(0.12), radius: 8, y: 2)
            .padding(.top, 8)
            .transition(.move(edge: .top).combined(with: .opacity))
            .allowsHitTesting(false)
        }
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
        var existing = Set(catalogo.photos.map(\.assetID))
        for id in photosPickerItems.compactMap(\.itemIdentifier) where existing.insert(id).inserted {
            catalogo.photos.append(Photo(assetID: id))
        }
        photosPickerItems = []
        save()
    }

    /// IDs das fotos escolhidas (✓), na ordem em que entraram no catálogo.
    var keptIDs: [String]{
        catalogo.sortedPhotos.filter { $0.isKept == true }.map(\.assetID)
    }

    /// Prepara os arquivos das fotos e abre a folha de compartilhamento (Instagram, editores, AirDrop…).
    func share(_ assetIDs: [String]){
        guard !isExporting, !assetIDs.isEmpty else { return }
        isExporting = true
        Task{
            let files = await PhotoLibrary.exportFiles(for: assetIDs)
            isExporting = false
            if files.isEmpty {
                show(.failed)
            } else {
                ShareSheet.present(files)
            }
        }
    }

    /// Salva na galeria uma cópia de cada foto com a data de hoje.
    func saveCopies(_ assetIDs: [String]){
        guard !isExporting, !assetIDs.isEmpty else { return }
        isExporting = true
        Task{
            let saved = (try? await PhotoLibrary.saveCopies(of: assetIDs)) ?? 0
            isExporting = false
            show(saved > 0 ? .saved(saved) : .failed)
        }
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
