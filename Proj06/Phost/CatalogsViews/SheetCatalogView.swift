//
//  SheetCatalogView.swift
//  Phost
//
//  Created by Lucca Pivoto on 14/07/25.
//
import SwiftUI
import PhotosUI
import SwiftData

/// Sheet para criar um catálogo novo ou editar o título e a capa de um existente.
struct SheetCatalogView: View{
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @StateObject private var catalogViewModel: CatalogViewModel
    @State private var showingAlert: Bool = false
    @State private var alertMessage: String = ""
    /// `nil` = criando um catálogo novo.
    private let catalogToEdit: CatalogModel?
    /// Catálogo criado agora (a Home abre ele quando a sheet fecha).
    private let onCreate: (CatalogModel) -> Void
    @FocusState private var isTitleFocused: Bool

    let limitTxt: Int = 20

    init(editing catalog: CatalogModel? = nil, onCreate: @escaping (CatalogModel) -> Void = { _ in }) {
        catalogToEdit = catalog
        self.onCreate = onCreate
        _catalogViewModel = StateObject(wrappedValue: CatalogViewModel(catalog: catalog))
    }

    private var isEditing: Bool { catalogToEdit != nil }

    /// iPhone deitado: sobra pouca altura, então as peças grandes encolhem.
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    private var isCompactHeight: Bool { verticalSizeClass == .compact }

    var body: some View {
        // Form padrão do sistema: seções com cabeçalho nativo e tudo rolando junto em telas baixas.
        // O nome vem primeiro (é o único passo obrigatório); a capa já começa preenchida.
        Form{
            Section("Catalog title"){
                TextField("Write something (\(limitTxt) max)", text: $catalogViewModel.catalogTitle)
                    .accessibilityLabel("Catalog title")
                    .focused($isTitleFocused)
                    .submitLabel(.done)
                    // "OK" do teclado cria (ou salva) direto; sem nome, só fecha o teclado.
                    .onSubmit{
                        if catalogViewModel.catalogTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            isTitleFocused = false
                        } else {
                            save()
                        }
                    }
                    .onChange(of: catalogViewModel.catalogTitle, {
                        catalogViewModel.catalogTitle = String(catalogViewModel.catalogTitle.prefix(limitTxt))
                    })
            }
            // Catálogo novo: já pode começar com as fotos de um álbum ou de um período.
            if !isEditing {
                StartingPhotosSection(model: catalogViewModel)
            }
            Section("Cover"){
                coverPicker
                    .frame(maxWidth: .infinity)
                    .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16))
                ScrollView(.horizontal , showsIndicators: false){
                    HStack(spacing: 14){
                        // Primeiro o "+", para ficar claro que dá para usar uma foto ou vídeo da galeria.
                        addCoverTile
                            .modifier(CoverTileWidth(isCompactHeight: isCompactHeight))
                        // A foto/vídeo que o usuário escolheu continua aqui depois de trocar por uma capa pronta.
                        if let custom = catalogViewModel.customCover {
                            customCoverTile(custom)
                                .modifier(CoverTileWidth(isCompactHeight: isCompactHeight))
                        }
                        ForEach(CoverPreset.all){ preset in
                            PresetsView(preset: preset,
                                        isSelected: catalogViewModel.cover == .preset(preset.id)){
                                catalogViewModel.choosePreset(preset)
                            }
                            .modifier(CoverTileWidth(isCompactHeight: isCompactHeight))
                        }
                    }
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        // Catálogo novo: o teclado já abre no nome, como "Novo Álbum" no app Fotos.
        .task{
            guard !isEditing else { return }
            try? await Task.sleep(for: .milliseconds(350)) // espera a sheet terminar de subir
            isTitleFocused = true
        }
        .navigationTitle(isEditing ? Text("Edit Catalog") : Text("Create Your Catalog"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(content: {
            ToolbarItem(placement: .cancellationAction){
                Button("Cancel"){ dismiss() }
                    .tint(.accentColor)
            }
            ToolbarItem(placement: .confirmationAction){
                // `.confirmationAction` já deixa o botão em negrito e na cor de destaque.
                Button(action: save){
                    isEditing ? Text("Save") : Text("Create")
                }
                .tint(.accentColor)
            }
        })
        .alert(alertMessage, isPresented: $showingAlert){
            Button("Ok", role: .cancel){}
        }
        .onChange(of: catalogViewModel.coverError){ _, message in
            guard let message else { return }
            alertMessage = message
            showingAlert = true
            catalogViewModel.coverError = nil
        }
    }

    /// Capa num cartão simples 4:3 (~62% da largura em pé). Sem capa, mostra um convite
    /// para escolher foto ou vídeo; tocar abre a galeria nos dois casos.
    private var coverPicker: some View{
        PhotosPicker(selection: $catalogViewModel.selectedPickerImage,
                     matching: .any(of: [.images, .videos])){
            Color.clear
                .aspectRatio(4.0 / 3.0, contentMode: .fit)
                .overlay{
                    if catalogViewModel.cover != nil{
                        CoverView(cover: catalogViewModel.cover)
                    } else {
                        VStack(spacing: 8){
                            Image(systemName: "photo.badge.plus")
                                .font(.largeTitle)
                            Text("Choose a photo or video")
                                .font(.subheadline)
                                .multilineTextAlignment(.center)
                        }
                        .foregroundStyle(.tint)
                        .padding()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.fill.tertiary)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .containerRelativeFrame(.horizontal){ width, _ in
                    isCompactHeight ? min(width * 0.35, 220) : min(width * 0.62, 320)
                }
        }
        .buttonStyle(.plain)
        .overlay{
            if catalogViewModel.isLoadingCover {
                ProgressView()
                    .padding()
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .disabled(catalogViewModel.isLoadingCover)
        .accessibilityLabel("Cover")
        .accessibilityValue(coverDescription)
        .accessibilityHint("Opens your library to choose a photo or a video for the cover")
    }

    /// Cartão com um "+": abre a galeria para escolher uma foto ou vídeo como capa.
    private var addCoverTile: some View{
        PhotosPicker(selection: $catalogViewModel.selectedPickerImage,
                     matching: .any(of: [.images, .videos])){
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(.fill.tertiary)
                .aspectRatio(131.0 / 80.0, contentMode: .fit)
                .overlay{
                    if catalogViewModel.isLoadingCover {
                        ProgressView()
                    } else {
                        Image(systemName: "plus")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(.tint)
                    }
                }
        }
        .buttonStyle(.plain)
        .disabled(catalogViewModel.isLoadingCover)
        .accessibilityLabel("Choose a photo or video")
        .accessibilityHint("Opens your library to choose a photo or a video for the cover")
    }

    /// A foto ou vídeo do usuário, no mesmo formato das capas prontas. Tocar volta a usá-la.
    private func customCoverTile(_ custom: CoverChoice) -> some View{
        let isSelected = catalogViewModel.cover == custom
        let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
        return Button{
            catalogViewModel.chooseCustom()
        } label: {
            Color.clear
                .aspectRatio(131.0 / 80.0, contentMode: .fit)
                .overlay{ CoverView(cover: custom) }
                .clipShape(shape)
                .overlay{
                    if isSelected {
                        shape.strokeBorder(Color.highlight, lineWidth: 4)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Your photo or video")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var coverDescription: String {
        switch catalogViewModel.cover {
        case .image: String(localized: "Photo")
        case .video: String(localized: "Video, plays in a loop")
        case .preset(let id): String(localized: "\(CoverPreset.find(id)?.name ?? String(localized: "Animated")) design")
        case nil: String(localized: "None")
        }
    }

    private func save(){
        let title = catalogViewModel.catalogTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let cover = catalogViewModel.cover else{
            alertMessage = String(localized: "Choose a cover for your catalog!")
            showingAlert = true
            return
        }
        guard !title.isEmpty else{
            alertMessage = String(localized: "Give your catalog a name!")
            showingAlert = true
            return
        }
        do{
            var created: CatalogModel?
            if let catalogo = catalogToEdit {
                catalogo.title = title
                try catalogo.setCover(cover)
            } else {
                let catalogo = CatalogModel(title: title, imageShown: nil)
                try catalogo.setCover(cover)
                context.insert(catalogo)
                addStartingPhotos(to: catalogo)
                created = catalogo
            }
            try context.save()
            if let created { onCreate(created) }
            dismiss()
        } catch{
            print("Erro ao salvar o catálogo: \(error.localizedDescription)")
            alertMessage = String(localized: "Couldn't save the catalog.")
            showingAlert = true
        }
    }
}

private extension SheetCatalogView{
    /// Fotos do álbum ou do período escolhido, na ordem em que foram tiradas.
    func addStartingPhotos(to catalogo: CatalogModel){
        let ids = catalogViewModel.startingPhotoIDs
        guard catalogViewModel.photoSource != .none, !ids.isEmpty else { return }
        // A ordem do catálogo é a de `addedAt`: cada foto ganha um instante seguido do anterior.
        let base = Date.now
        for (index, id) in ids.enumerated() {
            let photo = Photo(assetID: id)
            photo.addedAt = base.addingTimeInterval(Double(index) * 0.001)
            catalogo.photos.append(photo)
        }
        // Como ao adicionar as primeiras fotos pela galeria: o lembrete é sobre fotos sem escolher.
        Reminder.requestPermission()
    }
}

/// Largura de cada cartão da fileira de capas: 2 de cada 5 "colunas" (~2,5 visíveis em qualquer
/// iPhone em pé). Deitado (altura compacta), ~4,5, para não virarem blocos enormes.
private struct CoverTileWidth: ViewModifier{
    let isCompactHeight: Bool

    func body(content: Content) -> some View{
        content.containerRelativeFrame(.horizontal, count: isCompactHeight ? 9 : 5, span: 2, spacing: 14)
    }
}

#Preview {
    NavigationStack {
        SheetCatalogView()
    }
    .modelContainer(for: CatalogModel.self, inMemory: true)
}
