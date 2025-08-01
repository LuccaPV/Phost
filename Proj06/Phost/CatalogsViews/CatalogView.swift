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
    
    //    @StateObject var tagsViewModel = TagsViewModel()
    var body: some View{
        VStack(){
            ZStack(){
                RoundedRectangle(cornerRadius: 20)
                    .frame(width: 140 , height: 110)
                    .foregroundStyle(Color.complementar)
                VStack(){
                    ScrollView(.horizontal, showsIndicators: false){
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
                    }
                    .frame(width: 140 , height: 110)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    //                    Image(caralogo.imageShown.pngData)
                    //                        .resizable()
                    //                        .frame(width: 100 , height: 100)
                }
                Text(catalogo.title ?? " ")
                    .font(.system(size: 24))
                    .fontWeight(.semibold)
            }
        }
    }
}


//#Preview {
//    CatalogView(catalogo: CatalogViewModel().catalogs.first!, viewModel: CatalogViewModel())
//}
