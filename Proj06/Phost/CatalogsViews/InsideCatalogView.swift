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
        .navigationTitle(catalogo.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(content:{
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
                    Button("Edit catalog", systemImage: "pencil"){
                        showingEdit = true
                    }
                    Button("Start choosing again", systemImage: "arrow.counterclockwise"){
                        showingResetConfirmation = true
                    }
                    .disabled(!catalogo.hasChoices)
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
        })
        .onChange(of: photosPickerItems){
            addPickedPhotos()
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
        // Botão fixo no rodapé, sobre o material da barra; a grade rola por baixo dele.
        .safeAreaInset(edge: .bottom){
            NavigationLink{
                ChoosingView(catalogo: catalogo)
            } label:{
                // Escolha já feita: o botão leva direto ao resultado em vez de perguntar a quantidade de novo.
                Group{
                    if catalogo.hasUndecided {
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
            .accessibilityHint(catalogo.hasUndecided
                ? Text("Go through the photos one by one and choose which ones to keep")
                : Text("Shows the photos you chose"))
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.bar)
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
            // O toque vale só para o cartão da foto.
            .contentShape(shape)
            // Segurar a foto mostra ela ampliada acima do menu, como no app Fotos.
            .contextMenu{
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
        var existing = Set(catalogo.photos.map(\.assetID))
        for id in photosPickerItems.compactMap(\.itemIdentifier) where existing.insert(id).inserted {
            catalogo.photos.append(Photo(assetID: id))
        }
        photosPickerItems = []
        save()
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
