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
    /// Mais novos primeiro. Sem ordem, o SwiftData não garante nenhuma e os catálogos trocavam de lugar.
    @Query(sort: [SortDescriptor(\CatalogModel.createdAt, order: .reverse),
                  SortDescriptor(\CatalogModel.title)])
    var catalogs: [CatalogModel]
    @State private var showingCreate = false
    /// Catálogo esperando confirmação para ser apagado.
    @State private var catalogToDelete: CatalogModel?
    /// Catálogo aberto na sheet de edição (pelo menu de contexto).
    @State private var catalogToEdit: CatalogModel?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Catálogo com fotos arrastadas em cima dele, para destacar.
    @State private var dropTarget: PersistentIdentifier?
    /// Muda a cada soltar que deu certo: dispara a vibração.
    @State private var dropCount = 0
    /// Muda ao puxar a biblioteca para baixo: recria os players das capas em vídeo.
    @State private var videoRefresh = 0
    /// Catálogos abertos (a pilha da navegação).
    @State private var path: [CatalogModel] = []
    /// Catálogo criado agora: abre sozinho quando a sheet fecha, já com a galeria aberta.
    @State private var justCreated: CatalogModel?

    /// Grade como a aba "Álbuns" do Fotos: 2 colunas em qualquer iPhone em pé,
    /// mais em paisagem, e 1 coluna com texto de tamanho de acessibilidade.
    private var columns: [GridItem] {
        dynamicTypeSize.isAccessibilitySize
            ? [GridItem(.flexible())]
            : [GridItem(.adaptive(minimum: 150, maximum: 240), spacing: 16)]
    }

    var body: some View{
        NavigationStack(path: $path){
            ScrollView{
                LazyVGrid(columns: columns, alignment: .leading, spacing: 20){
                    ForEach(catalogs){catalogo in
                        NavigationLink(value: catalogo){
                            let isTarget = dropTarget == catalogo.persistentModelID
                            CatalogView(catalogo: catalogo)
                                // Caixa verde em volta da capa e do nome, com folga para não encostar no texto.
                                .padding(10)
                                .background{
                                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                                        .fill(Color.highlight.opacity(isTarget ? 0.12 : 0))
                                        .strokeBorder(Color.highlight.opacity(isTarget ? 1 : 0), lineWidth: 3)
                                }
                                .padding(-10)
                                // Cresce junto com a caixa (o efeito vem depois dela).
                                .scaleEffect(isTarget ? 1.04 : 1)
                                .animation(.snappy(duration: 0.2), value: isTarget)
                        }
                        .buttonStyle(.plain)
                        // Fotos arrastadas de outro catálogo (segurando com um dedo e voltando com o outro).
                        .onDrop(of: [PhotoTransfer.type], delegate: PhotoDropDelegate(
                            target: catalogo,
                            context: context,
                            onTargeted: { over in
                                if over { dropTarget = catalogo.persistentModelID }
                                else if dropTarget == catalogo.persistentModelID { dropTarget = nil }
                            },
                            onDrop: { moved in
                                guard moved > 0 else { return }
                                dropCount += 1
                                // Um String(localized:) por texto: dentro de um ternário o Xcode não os
                                // extrai para o Localizable (ficavam marcados como sem uso).
                                let announcement = moved == 1
                                    ? String(localized: "Photo moved to “\(catalogo.title)”")
                                    : String(localized: "\(moved) photos moved to “\(catalogo.title)”")
                                AccessibilityNotification.Announcement(announcement).post()
                            }))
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
                                catalogo.delete(from: context)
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
            // Fora das capas não dá para soltar: o arrasto mostra o 🚫, como dentro de um catálogo.
            .onDrop(of: [PhotoTransfer.type], delegate: NoDropArea())
            // Puxar para baixo atualiza a biblioteca: as capas em vídeo recomeçam do zero.
            .refreshable{ videoRefresh += 1 }
            .environment(\.coverVideoRefresh, videoRefresh)
            .sensoryFeedback(.success, trigger: dropCount)
            .navigationTitle("Your catalogs")
            .navigationDestination(for: CatalogModel.self){ catalogo in
                InsideCatalogView(catalogo: catalogo, opensPickerOnAppear: catalogo == justCreated)
            }
            // De volta à Home, o catálogo novo deixa de ser novo (não abre a galeria de novo).
            .onChange(of: path){ _, path in
                if path.isEmpty { justCreated = nil }
            }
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
            .sheet(isPresented: $showingCreate, onDismiss: {
                // Criou: entra direto no catálogo, em vez de deixar a pessoa procurar ele na Home.
                if let justCreated { path = [justCreated] }
            }){
                NavigationStack{
                    SheetCatalogView(onCreate: { justCreated = $0 })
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
