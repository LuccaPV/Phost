//
//  Catalog.swift
//  Proj06
//
//  Created by Lucca Pivoto on 14/07/25.
//
import SwiftUI
import Foundation

struct SheetCatalogView: View{
    @StateObject var viewModel = TagsViewModel()
    @StateObject var catalogViewModel = CatalogViewModel()
    var imageWidth: CGFloat = 156
    var imageHeight: CGFloat = 130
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
                    if catalogViewModel.selectedImage != nil{
                        catalogViewModel.selectedImage?
                            .resizable()
                            .frame(width: imageWidth, height: imageHeight)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    Text("or select a file from your iPhone")
                        .italic()
                        .font(.system(size : 13))
                }
            }
            Text(catalogViewModel.catalogTitle)
                .font(.system(size : 32))
                .fontWeight(.semibold)
            List{
                Section(header: Text("Presets")
                    .headerProminence(.increased)
                    .font(.system(size: 24))
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)){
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
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)){
                        TextField("Write something (15 max)", text: $catalogViewModel.catalogTitle)
                            .onChange(of: catalogViewModel.catalogTitle, {
                                catalogViewModel.catalogTitle = String(catalogViewModel.catalogTitle.prefix(limitTxt))
                            })
                    }
                Section(header: Text("Catalog Tags")
                    .headerProminence(.increased)
                    .font(.system(size: 24))
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)){
                        Button {
                            catalogViewModel.showTags.toggle()
                        }
                        
                        label: {Image(systemName: "chevron.down")
                        }
                        .contextMenu{
                            ForEach(viewModel.tags , id:\.id){tag in
                                if tag.isChecked{
                                    SheetTagView()
                                }
                            }
                        }
                    }
            }
            
            .navigationTitle(Text("Create Your Catalog")
                .font(.system(size: 24)))
        }.toolbar(){
            ToolbarItem() {
                Button() {
                    catalogViewModel.createCatalogs(id: catalogViewModel.id, atachedTags: catalogViewModel.atachedTags,
                        catalogTitle: catalogViewModel.catalogTitle,
                        imagesAttached: catalogViewModel.dateVector,
                        imageShown: catalogViewModel.selectedImage.pngData() ?? Data())
                }label: {
                    Text("Create Catalog")
                        .foregroundStyle(Color.highlight)
                        .fontWeight(.bold)
                }
            }
            
        }.task{
            catalogViewModel.vectorToData(catalogViewModel.attachedImages)
        }
    }
}


#Preview {
    SheetCatalogView()
}
