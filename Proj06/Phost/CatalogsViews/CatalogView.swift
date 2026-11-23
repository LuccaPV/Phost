//
//  CatalogView.swift
//  Phost
//
//  Created by Lucca Pivoto on 22/07/25.
//
import SwiftUI

///Struct encarregada da representação vizual do catalogo na Home
struct CatalogView: View{
    let catalogo: CatalogModel
    var body: some View{
        HStack(){
            ZStack(){
                RoundedRectangle(cornerRadius: 20)
                    .frame(width: 140 , height: 110)
                    .foregroundStyle(Color.complementar)
                Image(uiImage: catalogo.imageShown.flatMap { UIImage(data: $0) } ?? UIImage())
                    .resizable()
                    .scaledToFill()
                    .frame(width: 110 , height: 83)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            Text(catalogo.title)
                .font(.system(size: 24))
                .fontWeight(.semibold)
        }
    }
}
