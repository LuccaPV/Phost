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
    /// Catálogo aberto na sheet de edição (pelo menu de contexto).
    @State private var catalogToEdit: CatalogModel?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Grade como a aba "Álbuns" do Fotos: 2 colunas em qualquer iPhone em pé,
    /// mais em paisagem, e 1 coluna com texto de tamanho de acessibilidade.
    private var columns: [GridItem] {
        dynamicTypeSize.isAccessibilitySize
            ? [GridItem(.flexible())]
            : [GridItem(.adaptive(minimum: 150, maximum: 240), spacing: 16)]
    }

    var body: some View{
        NavigationStack(){
            ScrollView{
                LazyVGrid(columns: columns, alignment: .leading, spacing: 20){
                    ForEach(catalogs){catalogo in
                        NavigationLink(destination: InsideCatalogView(catalogo: catalogo)){
                            CatalogView(catalogo: catalogo)
                        }
                        .buttonStyle(.plain)
                        // Segurar o álbum mostra as ações, como no app Fotos.
                        .contextMenu{
                            Button("Edit catalog", systemImage: "pencil"){
                                catalogToEdit = catalogo
                            }
                            Button("Delete catalog", systemImage: "trash", role: .destructive){
                                catalogToDelete = catalogo
                            }
                        }
                        .accessibilityAction(named: "Edit catalog"){
                            catalogToEdit = catalogo
                        }
                        .accessibilityAction(named: "Delete catalog"){
                            catalogToDelete = catalogo
                        }
                        // A confirmação fica presa ao álbum para aparecer junto dele.
                        .confirmationDialog("Delete “\(catalogo.title)”?",
                                            isPresented: isPresented(catalogo, in: $catalogToDelete),
                                            titleVisibility: .visible){
                            Button("Delete catalog", role: .destructive){
                                if let video = catalogo.coverVideoFile { CoverStorage.remove(video) }
                                context.delete(catalogo)
                                try? context.save()
                            }
                        } message: {
                            Text("The photos stay in your library.")
                        }
                    }
                }
                .padding()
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
                    // Símbolo simples do sistema: no iOS 26 ganha o fundo de vidro da barra automaticamente.
                    Button("Create catalog", systemImage: "plus"){
                        showingCreate = true
                    }
                    // No iOS 26 os itens da barra ficam pretos por padrão; aqui seguem a cor do app.
                    .tint(.accentColor)
                }
            })
            .sheet(isPresented: $showingCreate){
                NavigationStack{
                    SheetCatalogView()
                }
            }
            .sheet(item: $catalogToEdit){ catalogo in
                NavigationStack{
                    SheetCatalogView(editing: catalogo)
                }
            }
        }
    }

    /// `true` só para o catálogo guardado em `state`. Cada álbum tem a própria confirmação,
    /// e assim no iOS 26 o balão sai do álbum tocado, não do topo da tela.
    private func isPresented(_ catalogo: CatalogModel, in state: Binding<CatalogModel?>) -> Binding<Bool> {
        Binding(get: { state.wrappedValue == catalogo },
                set: { if !$0 { state.wrappedValue = nil } })
    }
}

#Preview {
    YourCatalogsView()
        .modelContainer(for: CatalogModel.self, inMemory: true)
}
