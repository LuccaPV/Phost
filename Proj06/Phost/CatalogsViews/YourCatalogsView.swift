//
//  YourCatalogsView.swift
//  Phost
//
//  Created by Lucca Pivoto on 21/07/25.
//
import SwiftUI
import SwiftData

struct YourCatalogsView: View{
    @Environment(\.modelContext) private var context
    @Query var catalogs: [CatalogModel]
    @State private var showingCreate = false
    /// Catálogo esperando confirmação para ser apagado.
    @State private var catalogToDelete: CatalogModel?

    var body: some View{
        NavigationStack(){
            List(){
                ForEach(catalogs){catalogo in
                    NavigationLink(destination: InsideCatalogView(catalogo: catalogo)){
                        CatalogView(catalogo: catalogo)
                    }
                    .swipeActions(allowsFullSwipe: false){
                        // Sem `role: .destructive` para a linha não sumir antes da confirmação.
                        Button {
                            catalogToDelete = catalogo
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        .tint(.red)
                    }
                    .accessibilityAction(named: "Delete catalog"){
                        catalogToDelete = catalogo
                    }
                }
            }
            .overlay{
                if catalogs.isEmpty {
                    ContentUnavailableView{
                        Label("No catalogs yet", systemImage: "photo.stack")
                    } description: {
                        Text("Create a catalog to start choosing your photos.")
                    } actions: {
                        Button("Create catalog"){ showingCreate = true }
                            .buttonStyle(.borderedProminent)
                            .tint(.highlight)
                    }
                }
            }
            .navigationTitle("Your catalogs")
            .toolbar(content: {
                ToolbarItem(placement: .topBarTrailing){
                    Button{
                        showingCreate = true
                    } label:{
                        Image(systemName: "plus.app.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(Color.highlight)
                    }
                    .accessibilityLabel("Create catalog")
                }
            })
            .sheet(isPresented: $showingCreate){
                NavigationStack{
                    SheetCatalogView()
                }
            }
            .confirmationDialog(
                "Delete “\(catalogToDelete?.title ?? "")”?",
                isPresented: Binding(get: { catalogToDelete != nil }, set: { if !$0 { catalogToDelete = nil } }),
                titleVisibility: .visible,
                presenting: catalogToDelete
            ){ catalogo in
                Button("Delete catalog", role: .destructive){
                    if let video = catalogo.coverVideoFile { CoverStorage.remove(video) }
                    context.delete(catalogo)
                    try? context.save()
                }
            } message: { _ in
                Text("The photos stay in your library.")
            }
        }
    }
}

#Preview {
    YourCatalogsView()
        .modelContainer(for: CatalogModel.self, inMemory: true)
}
