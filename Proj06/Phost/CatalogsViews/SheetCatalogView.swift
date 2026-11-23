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
        // Uma lista só: em telas baixas (iPhone SE, paisagem) tudo rola junto, nada fica cortado.
        List{
            Section{
                coverSection
                    .frame(maxWidth: .infinity)
            }
            Section(header: Text("Presets")
                .headerProminence(.increased)
                .font(.system(size: 24))
                .fontWeight(.semibold)){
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
            Section(header: Text("Catalog title")
                .headerProminence(.increased)
                .font(.system(size: 24))
                .fontWeight(.semibold)){
                    TextField("Write something (\(limitTxt) max)", text: $catalogViewModel.catalogTitle)
                        .accessibilityLabel("Catalog title")
                        .onChange(of: catalogViewModel.catalogTitle, {
                            catalogViewModel.catalogTitle = String(catalogViewModel.catalogTitle.prefix(limitTxt))
                        })
                }
        }
        .navigationTitle(isEditing ? "Edit Catalog" : "Create Your Catalog")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(content: {
            ToolbarItem(placement: .cancellationAction){
                Button("Cancel"){ dismiss() }
            }
            ToolbarItem(placement: .confirmationAction){
                Button(action: save){
                    Text(isEditing ? "Save" : "Create")
                        .foregroundStyle(Color.highlight)
                        .fontWeight(.bold)
                }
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

    /// Título, caixa da capa e prévia do nome. A caixa mantém a proporção 234:186
    /// do design original e ocupa ~62% da largura disponível.
    private var coverSection: some View{
        VStack(spacing: 8){
            Text("Choose your bundle")
                .font(.system(size : 20))
                .fontWeight(.medium)
                .accessibilityAddTraits(.isHeader)
            RoundedRectangle(cornerRadius: 15)
                .foregroundStyle(.complementar)
                .aspectRatio(234.0 / 186.0, contentMode: .fit)
                .containerRelativeFrame(.horizontal){ width, _ in
                    isCompactHeight ? min(width * 0.35, 220) : min(width * 0.62, 320)
                }
                .overlay{
                    GeometryReader{ box in
                        coverPicker(box: box.size)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            Text(catalogViewModel.catalogTitle)
                .font(.system(size : 32))
                .fontWeight(.semibold)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                // Repete o campo de título; não precisa ser lido duas vezes.
                .accessibilityHidden(true)
        }
    }

    private func coverPicker(box: CGSize) -> some View{
        PhotosPicker(selection: $catalogViewModel.selectedPickerImage,
                     matching: .any(of: [.images, .videos])){
            if catalogViewModel.cover != nil{
                CoverView(cover: catalogViewModel.cover)
                    .frame(width: box.width * 180 / 234, height: box.height * 150 / 186)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            } else {
                VStack(spacing: box.height * 0.04){
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: box.height * 0.45))
                        .foregroundStyle(Color.primary)
                    Text("select a photo or video from your iPhone")
                        .italic()
                        .font(.system(size: max(11, box.width * 0.056)))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: box.width * 0.9)
                }
            }
        }
        .overlay{
            if catalogViewModel.isLoadingCover {
                ProgressView()
                    .padding()
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
            }
        }
        .disabled(catalogViewModel.isLoadingCover)
        .accessibilityLabel("Cover")
        .accessibilityValue(coverDescription)
        .accessibilityHint("Opens your library to choose a photo or a video for the cover")
    }

    private var coverDescription: String {
        switch catalogViewModel.cover {
        case .image: "Photo"
        case .video: "Video, plays in a loop"
        case .preset(let id): "\(CoverPreset.find(id)?.name ?? "Animated") design"
        case nil: "None"
        }
    }

    private func save(){
        let title = catalogViewModel.catalogTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let cover = catalogViewModel.cover else{
            alertMessage = "Escolha uma capa para seu catalogo!"
            showingAlert = true
            return
        }
        guard !title.isEmpty else{
            alertMessage = "Dê um nome para seu catalogo!"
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
            alertMessage = "Não foi possível salvar o catálogo."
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
