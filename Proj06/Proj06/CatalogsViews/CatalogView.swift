//
//  CatalogWidgetView.swift
//  Proj06
//
//  Created by Lucca Pivoto on 22/07/25.
//
import SwiftUI
import Foundation

struct CatalogView: View{
    @StateObject var viewModel = CatalogViewModel()
    var title: String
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
                }
                Text(title)
                    .font(.system(size: 24))
                    .fontWeight(.semibold)
            }
            
        }
    }
}


#Preview {
    CatalogView(title: "Exemplo")
}
