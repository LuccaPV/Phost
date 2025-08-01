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
    var body: some View{
        NavigationStack(){
            VStack{
                ScrollView{
                    VStack{
                        RoundedRectangle(cornerRadius: 20)
                            .frame(width: 100 , height: 100)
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
                RoundedRectangle(cornerRadius: 40)
                    .frame(width: .infinity , height: 70)
                    .padding()
                    .foregroundStyle(.highlight)
            }
            
        }
    }
}

#Preview(){
    InsideCatalogView()
}
