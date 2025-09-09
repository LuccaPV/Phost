//
//  InsideCatalogView.swift
//  Proj06
//
//  Created by Lucca Pivoto on 30/07/25.
//

import Foundation
import SwiftUI
import PhotosUI

///Struct encarregada da representação vizual da parte interna do catalogo(Incompleta)
struct InsideCatalogView: View{
    
    @State var catalogo: Catalog
    @State var image: [UserImage]
    
    @ObservedObject var catalogImage: Catalog_ImageViewModel
    @ObservedObject var catalogViewModel: CatalogViewModel
    @ObservedObject var imageViewModel: ImageViewModel
    @State var catalogUIImages: [UIImage] = []
    @State var photosPickerItems: [PhotosPickerItem] = []
    @State var vstackOrientation: HorizontalAlignment = .center
    
    var body: some View{
        NavigationStack(){
            if !catalogUIImages.isEmpty {
                hasImages
            } else {
                noImages
            }
        }
        .onAppear{
            catalogImage.getRelationships()
            catalogUIImages = showAllImages(getAllImages( image , getAllImagesIds(catalogo, catalogImage.relationships)))
        }.toolbar(content:{
            ToolbarItem(placement: .topBarTrailing){
                PhotosPicker(selection: $photosPickerItems , matching: .images){
                    Image(systemName: "plus.app.fill")
                        .font(.system(size: 32))
                        .foregroundStyle(Color.highlight)
                }
            }
        })
        .onAppear(){
            catalogImage.getRelationships()
            catalogImage.getNumberOfPics()
        }
        .onChange(of: photosPickerItems){
            //Esta task realiza a conversão de uma foto para uma UIImage
            Task{
                for item in photosPickerItems{
                    if let data = try? await item.loadTransferable(type: Data.self){
                        if let image = UIImage(data: data){
                            catalogUIImages.append(image)
                            let imageUUID = UUID()
                            imageViewModel.createImage(imageUUID, imageViewModel.imageToData(image))
                            
                            catalogImage.createRelationship(catalogID: catalogViewModel.id, imageUUID)
                        }
                    }
                }
                photosPickerItems.removeAll()
            }
        }
    }
    
    @ViewBuilder private var hasImages: some View{
        VStack{
            ZStack(){
                ScrollView(){
                    HStack(spacing: 0){
                        ForEach(catalogUIImages, id: \.self){ userImage in
                            Image(uiImage: userImage)
                                .resizable()
                                .frame(width: 100, height: 150)//(2:4)
                                .scaledToFill()
                            
                        }
                    }
                }
                .frame(maxWidth: .infinity , maxHeight: 550)
                .padding(.horizontal)
                .background(.complementar)
                .mask(
                    RoundedRectangle(cornerRadius: 10)
                        .frame(maxWidth: .infinity , maxHeight: 550)
                        .padding(.horizontal)
                )
            }
            Text("\(catalogUIImages.count) images")
                .fontWeight(.semibold)
            Spacer()
            NavigationLink(){
                CardStackView()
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
        .padding(.top , 32)
        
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
}


private extension InsideCatalogView{
    func getAllImagesIds(_ catalogid: Catalog, _ catalogs_images: [Catalog_Image]) -> [UUID]{
        var result: [UUID] = []
        print(catalogs_images)
        for relationship in catalogs_images {
            if catalogid.id == relationship.catalogID{
                result.append(relationship.imageID!)
            }
        }
        return result
    }
    func getAllImages(_ userImage : [UserImage], _ imagesIds : [UUID]) -> [Data]{
        //        var result: [Data] =  []
        //        for imagesId in imagesIds {
        //            if userImage.id == imagesId {
        //                result.append(userImage.image!)
        //            }
        //        }
        
        let result: [UserImage] = userImage.filter { image in
            imagesIds.contains(image.id!)
        }
        
        return result.compactMap { $0.image }
        
    }
    func showAllImages(_ dataVector: [Data]) -> [UIImage]{
        var result: [UIImage] = []
        for data in dataVector{
            result.append(imageViewModel.dataToImage(data))
        }
        return result
    }
    
    //    func test() {
    //        let uuids = [UUID(), UUID(), UUID()]
    //
    //
    //        getAllImages(imageViewModel.images, uuids)
    //
    //    }
}
