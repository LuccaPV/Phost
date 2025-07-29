//
//  YourCatalogsView.swift
//  Proj06
//
//  Created by Lucca Pivoto on 21/07/25.
//
import SwiftUI
import Foundation

struct YourCatalogsView: View{
    var catalogViewModel = CatalogViewModel()
    let paddingValue: Int = 40
    var body: some View{
        NavigationStack(){
            ScrollView(showsIndicators: false){
                    ForEach(catalogViewModel.catalogs){catalogo in
                        CatalogView(title: catalogo.title ?? "alalalalala")
                    }
                
            }
            .navigationTitle("Your catalogs")
            .toolbar(content: {
                ToolbarItem(placement: .topBarTrailing){
                Image(systemName: "square.grid.2x2")
                    .font(.system(size: 28))
                    .foregroundStyle(Color.gray)
            }
            ToolbarItem(placement: .topBarTrailing){
                NavigationLink() {
                    SheetCatalogView()
                }label: {
                    Image(systemName: "plus.app.fill")
                        .font(.system(size: 32))
                        .foregroundStyle(Color.highlight)
                }
            }
            })
        }
        .task {
                catalogViewModel.getCatalog()
        }
    }
    
}







#Preview {
    YourCatalogsView()
}
