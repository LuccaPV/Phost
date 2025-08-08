//
//  Catalog.swift
//  Proj06
//
//  Created by Lucca Pivoto on 14/07/25.
//
import SwiftUI
import Foundation
import PhotosUI

struct SheetCatalogView: View{
    //    @StateObject var tagViewModel = TagsViewModel()
    @StateObject var catalogImageViewModel = Catalog_ImageViewModel()
    @Environment(\.dismiss) private var dismiss
    @StateObject var catalogViewModel = CatalogViewModel()
    @StateObject var imageViewModel = ImageViewModel()
    
    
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
                    if catalogViewModel.selectedUIImage != nil{
                        PhotosPicker(selection: $catalogViewModel.selectedPickerImage){
                            Image(uiImage: catalogViewModel.selectedUIImage!)
                                .resizable()
                                .frame(width: imageWidth, height: imageHeight)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                    }else {
                        PhotosPicker(selection: $catalogViewModel.selectedPickerImage){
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
                    TextField("Write something (15 max)", text: $catalogViewModel.catalogTitle)
                        .onChange(of: catalogViewModel.catalogTitle, {
                            catalogViewModel.catalogTitle = String(catalogViewModel.catalogTitle.prefix(limitTxt))
                        })
                }
            //            Section(header: Text("Catalog Tags")
            //                .headerProminence(.increased)
            //                .font(.system(size: 24))
            //                .fontWeight(.semibold))
            //            {
            //                ForEach(tagViewModel.tags , id:\.id){tag in
            //                    HStack{
            //                        Button(){
            //                            tag.
            //                        } label:{
            //                            if tag.isChecked{
            //                                Image(systemName: "square.fill")}
            //                            else{
            //                                Image(systemName: "square")
            //                            }
            //
            //                        }
            //                        SheetTagView(tagColor: tag.color, tagTitle: tag.name)
            //                    }
            //                }
        }.navigationTitle("Create Your Catalog")
            .toolbar(content: {
                ToolbarItem {
                    Button {
                        catalogViewModel.selectedImage = catalogViewModel.selectedUIImage?.pngData()
                        
                        let catalogueUUID = UUID()
                        catalogViewModel.createCatalogs(id: catalogueUUID, catalogTitle: catalogViewModel.catalogTitle, imageShown: catalogViewModel.selectedImage!)
                        
                        let imageUUID = UUID()
                        imageViewModel.createImage(imageUUID, catalogViewModel.selectedImage!)
                        imageViewModel.createImage(imageUUID, catalogViewModel.selectedImage!)
                        imageViewModel.createImage(imageUUID, catalogViewModel.selectedImage!)
                        imageViewModel.createImage(imageUUID, catalogViewModel.selectedImage!)
                        
                        
                        
                        catalogImageViewModel.createRelationship( catalogID: catalogueUUID, imageUUID)
                        //                        catalogViewModel.selectedImage = catalogViewModel.selectedUIImage?.pngData()
                        //                        
                        //                        catalogViewModel.createCatalogs(id: catalogViewModel.id, catalogTitle: catalogViewModel.catalogTitle, imageShown: catalogViewModel.selectedImage!)
                        //                        
                        //                        imageViewModel.createImage(imageViewModel.id, catalogViewModel.selectedImage!)
                        //                        
                        //                        
                        //                        catalogImageViewModel.createRelationship( catalogID: catalogViewModel.id, imageViewModel.id)
                        
                        dismiss()
                    } label: {
                        Text("Create Catalog")
                            .foregroundStyle(Color.highlight)
                            .fontWeight(.bold)
                    }
                }
            })
    }
    
    //            .font(.system(size: 24)))
    
}






#Preview {
    SheetCatalogView()
}
