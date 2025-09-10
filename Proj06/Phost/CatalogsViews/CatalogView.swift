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
    @State var catalogo: CatalogModel
    @ObservedObject var viewModel: CatalogViewModel
    var body: some View{
        HStack(){
            ZStack(){
                RoundedRectangle(cornerRadius: 20)
                    .frame(width: 140 , height: 110)
                    .foregroundStyle(Color.complementar)
                                VStack(){
                                        Image(uiImage: viewModel.dataToImage(catalogo.imageShown ?? Data()))
                                        .resizable()
                                        .frame(width: 110 , height: 83)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
            }
            Text(catalogo.title)
                .font(.system(size: 24))
                .fontWeight(.semibold)
        }
    }
    
}
//#Preview {
//    CatalogView(catalogo: CatalogViewModel().catalogs.first!, viewModel: CatalogViewModel())
//}
