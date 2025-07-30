//
//  YourCatalogsView.swift
//  Proj06
//
//  Created by Lucca Pivoto on 21/07/25.
//
import SwiftUI
import Foundation

struct YourCatalogsView: View{
    @StateObject var catalogViewModel = CatalogViewModel()
    let paddingValue: Int = 40
    @State var showButton: Bool = false
    var body: some View{
        NavigationStack(){
            List(){
                ForEach(catalogViewModel.catalogs){catalogo in
                    NavigationLink(destination: EmptyView()){
                        CatalogView(catalogo: catalogo, viewModel: catalogViewModel)
                    }.swipeActions(allowsFullSwipe: false){
                        Button(role: .destructive) {
                            catalogViewModel.deleteCatalog(catalogo)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
            .refreshable {
                catalogViewModel.getCatalog()
            }
            .task {
                catalogViewModel.deleteAll(catalogViewModel.catalogs)
                catalogViewModel.getCatalog()
                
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
        
    }
    
}







#Preview {
    YourCatalogsView()
}
