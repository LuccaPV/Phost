//
//  Catalog.swift
//  Proj06
//
//  Created by Lucca Pivoto on 14/07/25.
//
import SwiftUI
import Foundation
import PhotosUI
import SwiftData

struct SheetCatalogView: View{
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @ObservedObject var catalogViewModel: CatalogViewModel
    @State var showingAlert: Bool = false
    @State private var alertMessage: String = ""
    
    
    var imageWidth: CGFloat = 180
    var imageHeight: CGFloat = 150
    let limitTxt: Int = 20
    
    var body: some View {
        VStack{
            Text("Chose your bundle")
                .font(.system(size : 20))
                .fontWeight(.medium)
            ZStack{
                RoundedRectangle(cornerRadius: 15)
                    .frame(width: 234 , height: 186)
                    .foregroundStyle(.complementar)
                VStack(){
                    if let cover = catalogViewModel.coverPreview{
                        PhotosPicker(selection: $catalogViewModel.selectedPickerImage, matching: .images){
                            Image(uiImage: cover)
                                .resizable()
                                .scaledToFill()
                                .frame(width: imageWidth, height: imageHeight)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                    }else {
                        PhotosPicker(selection: $catalogViewModel.selectedPickerImage, matching: .images){
                            VStack{
                                Image(systemName: "square.and.arrow.down")
                                    .foregroundStyle(.black)
                                    .font(.system(size: 120))
                                    .frame(width: imageWidth, height: imageHeight)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                Text("select a file from your iPhone")
                                    .italic()
                                    .font(.system(size : 13))
                            }
                        }
                    }
                }
            }
        }
        .onDisappear(){
            catalogViewModel.reset()
        }
        Text(catalogViewModel.catalogTitle)
            .font(.system(size : 32))
            .fontWeight(.semibold)
        List{
            Section(header: Text("Presets")
                .headerProminence(.increased)
                .font(.system(size: 24))
                .fontWeight(.semibold)){
                    ScrollView(.horizontal , showsIndicators: false){
                        HStack(spacing: 14){
                            PresetsView()
                            PresetsView()
                            PresetsView()
                        }
                    }
                }
            Section(header: Text("Catalog title")
                .headerProminence(.increased)
                .font(.system(size: 24))
                .fontWeight(.semibold)){
                    TextField("Write something (\(limitTxt) max)", text: $catalogViewModel.catalogTitle)
                        .onChange(of: catalogViewModel.catalogTitle, {
                            catalogViewModel.catalogTitle = String(catalogViewModel.catalogTitle.prefix(limitTxt))
                        })
                }
        }.navigationTitle("Create Your Catalog")
            .toolbar(content: {
                ToolbarItem {
                    Button {
                        let title = catalogViewModel.catalogTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard let cover = catalogViewModel.coverThumbnail else{
                            alertMessage = "Escolha uma foto para seu catalogo!"
                            showingAlert = true
                            return
                        }
                        guard !title.isEmpty else{
                            alertMessage = "Dê um nome para seu catalogo!"
                            showingAlert = true
                            return
                        }
                        context.insert(CatalogModel(title: title, imageShown: cover))
                        try? context.save()
                        dismiss()
                    }
                    label: {
                        Text("Create Catalog")
                            .foregroundStyle(Color.highlight)
                            .fontWeight(.bold)
                    }
                    .alert(isPresented: $showingAlert){
                        Alert(
                            title: Text(alertMessage),
                            dismissButton: .default(Text("Ok")))
                    }
                }
            })
    }
}

#Preview {
    NavigationStack {
        SheetCatalogView(catalogViewModel: CatalogViewModel())
    }
    .modelContainer(for: CatalogModel.self, inMemory: true)
}
