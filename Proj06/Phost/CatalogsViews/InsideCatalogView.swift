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

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 3)

    var body: some View{
        VStack{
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
                    Image(systemName: "plus.app.fill")
                        .font(.system(size: 32))
                        .foregroundStyle(Color.highlight)
                }
                .accessibilityLabel("Add photos")
            }
        })
        .onChange(of: photosPickerItems){
            addPickedPhotos()
        }
        // Só pede permissão quando há fotos para mostrar; roda de novo quando a primeira foto entra.
        .task(id: catalogo.photos.isEmpty){
            guard !catalogo.photos.isEmpty else { return }
            libraryAccess = await PhotoLibrary.requestAccess()
        }
    }

    @ViewBuilder private var hasImages: some View{
        ScrollView{
            LazyVGrid(columns: columns, spacing: 4){
                ForEach(catalogo.sortedPhotos){ photo in
                    AssetImage(assetID: photo.assetID)
                        .aspectRatio(1, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(alignment: .topTrailing){
                            if let kept = photo.isKept{
                                Image(systemName: kept ? "checkmark.circle.fill" : "xmark.circle.fill")
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(.white, kept ? Color.greenTag : Color.redTag)
                                    .font(.title3)
                                    .padding(4)
                                    .accessibilityLabel(kept ? "Kept" : "Nope")
                            }
                        }
                        .contextMenu{
                            Button("Remove from catalog", systemImage: "trash", role: .destructive){
                                remove(photo)
                            }
                        }
                }
            }
            .padding(.horizontal)
        }
        .padding(.top, 16)
        Text("\(catalogo.photos.count) images")
            .fontWeight(.semibold)
        NavigationLink(){
            CardStackView(catalogo: catalogo)
        } label:{
            ZStack(alignment: .center){
                RoundedRectangle(cornerRadius: 40)
                    .frame(maxWidth: .infinity , maxHeight: 70)
                    .padding()
                    .foregroundStyle(.highlight)
                Text("Start Choosing")
                    .foregroundStyle(.white)
                    .fontWeight(.bold)
                    .font(.system(size: 32))
            }
        }
    }

    @ViewBuilder
    private var noImages: some View{
        ZStack{
            RoundedRectangle(cornerRadius: 10)
                .frame(maxWidth: .infinity , maxHeight: 550)
                .padding(.horizontal)
                .foregroundStyle(.complementar)
            VStack(alignment: .center){
                Image(systemName: "photo.badge.plus.fill")
                    .foregroundStyle(.black)
                    .font(.system(size: 120))
                Text("Choose some pics to show here :)")
                    .fontWeight(.semibold)
                    .font(.system(size: 20))
                    .padding(.bottom)
                Text("When you have photos in this catalog they will be displayed here")
                    .font(.system(size: 18))
                    .frame(width: 270)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top , 32)
        Spacer()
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

    func save(){
        do{
            try context.save()
        } catch{
            print("Erro ao salvar as fotos do catálogo: \(error.localizedDescription)")
        }
    }
}
