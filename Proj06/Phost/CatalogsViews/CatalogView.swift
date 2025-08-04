//
//  CatalogWidgetView.swift
//  Proj06
//
//  Created by Lucca Pivoto on 22/07/25.
//
import SwiftUI
import Foundation

///Struct encarregada da representação vizual do catalogo na Home
struct CatalogView: View{
    @State var catalogo: Catalog
    @ObservedObject var viewModel: CatalogViewModel
    @ObservedObject var imageViewModel: ImageViewModel
//    @ObservedObject var catalogImageViewModel: Catalog_ImageViewModel
    
    //@StateObject var tagsViewModel = TagsViewModel()
    var body: some View{
        HStack(){
            ZStack(){
                RoundedRectangle(cornerRadius: 20)
                    .frame(width: 140 , height: 110)
                    .foregroundStyle(Color.complementar)
                VStack(){
//                    ScrollView(.horizontal, showsIndicators: false){
                        Image(uiImage: imageViewModel.dataToImage(catalogo.imageShown ?? Data()))
                        .resizable()
                        .frame(width: 110 , height: 83)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        //                        HStack(spacing: 5){
                        //                            ForEach(tagsViewModel.tags , id:\.id){tag in
                        //                                if tag.isChecked{
                        //                                    TagView()
                        //                                }
                        //                            }
                        //                        }
                        //                        .padding(.top , 5)
                        //                        .padding(.leading , 20)
                        //                    }
//                    }
//                    .frame(width: 140 , height: 110)
//                    .clipShape(RoundedRectangle(cornerRadius: 20))
                }
            }
        }
        Text(catalogo.title ?? " ")
                .font(.system(size: 24))
                .fontWeight(.semibold)
    }
}


//#Preview {
//    CatalogView(catalogo: CatalogViewModel().catalogs.first!, viewModel: CatalogViewModel())
//}
