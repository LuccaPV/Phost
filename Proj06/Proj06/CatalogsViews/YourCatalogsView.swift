//
//  YourCatalogsView.swift
//  Proj06
//
//  Created by Lucca Pivoto on 21/07/25.
//
import SwiftUI
import Foundation

struct YourCatalogsView: View{
    let paddingValue: Int = 40
    var body: some View{
        NavigationStack(){
            Grid{
                GridRow{
                    HStack{
                        NavigationLink{
                            EmptyView()} label: {
                                RoundedRectangle(cornerRadius: 20)
                                    .frame(width: 100 , height: 100)
                            }
                        Spacer()
                        NavigationLink{
                            EmptyView()} label: {
                                RoundedRectangle(cornerRadius: 20)
                                    .frame(width: 100 , height: 100)
                            }
                    }
                }
                .padding(.bottom, 30)
                GridRow{
                    NavigationLink{
                        EmptyView()} label: {
                            RoundedRectangle(cornerRadius: 20)
                                .frame(width: 100 , height: 100)
                        }
                }
            }
            .padding(16)
            Spacer()
            .navigationTitle("Yor catalogs")
                .toolbar{
                    ToolbarItem(placement: .topBarTrailing){
                        Image(systemName: "square.grid.2x2")
                            .font(.system(size: 28))
                            .foregroundStyle(Color.gray)
                    }
                    ToolbarItem(placement: .topBarTrailing){
                        Image(systemName: "plus.app.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(Color.highlight)
                    }
                }
            
            
            
        }
    }
}




#Preview {
    YourCatalogsView()
}
