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

    let limitTxt: Int = 20

    init(editing catalog: CatalogModel? = nil) {
        catalogToEdit = catalog
        _catalogViewModel = StateObject(wrappedValue: CatalogViewModel(catalog: catalog))
    }

    private var isEditing: Bool { catalogToEdit != nil }

    /// iPhone deitado: sobra pouca altura, então as peças grandes encolhem.
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    private var isCompactHeight: Bool { verticalSizeClass == .compact }

    var body: some View {
        // Form padrão do sistema: seções com cabeçalho nativo e tudo rolando junto em telas baixas.
        Form{
            Section("Cover"){
                coverPicker
                    .frame(maxWidth: .infinity)
                    .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16))
            }
            Section("Presets"){
                ScrollView(.horizontal , showsIndicators: false){
                    HStack(spacing: 14){
                        ForEach(CoverPreset.all){ preset in
                            PresetsView(preset: preset,
                                        isSelected: catalogViewModel.cover == .preset(preset.id)){
                                catalogViewModel.choosePreset(preset)
                            }
                            // 2 de cada 5 "colunas": ~2,5 presets visíveis em qualquer iPhone em pé.
                            // Deitado (altura compacta), ~4,5, para não virarem blocos enormes.
                            .containerRelativeFrame(.horizontal, count: isCompactHeight ? 9 : 5,
                                                    span: 2, spacing: 14)
                        }
                    }
                }
            }
            Section("Catalog title"){
                TextField("Write something (\(limitTxt) max)", text: $catalogViewModel.catalogTitle)
                    .accessibilityLabel("Catalog title")
                    .onChange(of: catalogViewModel.catalogTitle, {
                        catalogViewModel.catalogTitle = String(catalogViewModel.catalogTitle.prefix(limitTxt))
                    })
            }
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
            if let catalogo = catalogToEdit {
                catalogo.title = title
                try catalogo.setCover(cover)
            } else {
                let catalogo = CatalogModel(title: title, imageShown: nil)
                try catalogo.setCover(cover)
                context.insert(catalogo)
                // Pede a permissão de notificação num momento que faz sentido: logo depois do primeiro catálogo.
                Reminder.requestPermission()
            }
            try context.save()
            dismiss()
        } catch{
            print("Erro ao salvar o catálogo: \(error.localizedDescription)")
            alertMessage = String(localized: "Couldn't save the catalog.")
            showingAlert = true
        }
    }
}

#Preview {
    NavigationStack {
        SheetCatalogView()
    }
    .modelContainer(for: CatalogModel.self, inMemory: true)
}
