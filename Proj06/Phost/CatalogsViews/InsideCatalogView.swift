//
//  InsideCatalogView.swift
//  Proj06
//
//  Created by Lucca Pivoto on 30/07/25.
//

import Foundation
import SwiftUI

///Struct encarregada da representação vizual da parte interna do catalogo(Incompleta)
struct InsideCatalogView: View{
    @StateObject var catalogViewModel = CatalogViewModel()
    @StateObject var imageViewModel = ImageViewModel()
    @StateObject var catalogImageViewModel = Catalog_ImageViewModel()
    var body: some View{
        NavigationStack(){
            VStack{
                ScrollView{
                    VStack{
                        RoundedRectangle(cornerRadius: 20)
//                        ForEach(catalogImageViewModel.relationships!){ Catalog_Image in
//                            
//                        }
                    }
                    .foregroundStyle(.highlight)
                    .padding(.horizontal)
                }
                .frame(width: .infinity , height: 500)
                .background(.white)
                Text("X images")
                    .padding()
                    .fontWeight(.semibold)
            }
            NavigationLink(){
                CardStackView()
            } label:{
                ZStack(alignment: .center){
                    RoundedRectangle(cornerRadius: 40)
                        .frame(width: .infinity , height: 70)
                        .padding()
                        .foregroundStyle(.highlight)
                    Text("Start Choosing")
                        .foregroundStyle(.white)
                        .fontWeight(.bold)
                        .font(.system(size: 32))
                }
            }
            
        }
    }
}

#Preview(){
    InsideCatalogView()
}
