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
        .onDisappear(){
            catalogViewModel.selectedPickerImage = nil
            catalogViewModel.selectedUIImage = nil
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
                        if let variavel = catalogViewModel.selectedUIImage{
                            catalogViewModel.selectedImage = catalogViewModel.imageToData(variavel)
                            context.insert(CatalogModel(title: catalogViewModel.catalogTitle, imageShown: catalogViewModel.selectedImage, images: catalogViewModel.images))
                            try? context.save()
                            dismiss()
                        } else{
                            showingAlert.toggle()
                        }
                    }
                    label: {
                        Text("Create Catalog")
                            .foregroundStyle(Color.highlight)
                            .fontWeight(.bold)
                    }
                    .alert(isPresented: $showingAlert){
                        Alert(
                            title: Text("Escolha uma foto para seu catalogo!"),
                            dismissButton: .default(Text("Ok")))
                    }
                }
            })
    }
    
    //            .font(.system(size: 24)))
    
}






//#Preview {
//    SheetCatalogView()
//}
