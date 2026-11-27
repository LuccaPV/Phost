//
//  PhotoNotice.swift
//  Phost
//
//  Exportar fotos (compartilhar ou salvar cópias) e o aviso em cápsula no topo da tela.
//  Usado pelo catálogo e pelo resumo da escolha.
//

import SwiftUI
import SwiftData

/// Aviso rápido no topo da tela.
enum PhotoNotice: Equatable {
    case saved(Int)
    case failed
    /// Fotos que chegaram de outro catálogo, arrastadas até a tela.
    case movedHere(Int)
    /// Fotos postas num álbum do app Fotos (o nome do álbum).
    case addedToAlbum(String)
    case favorited
    /// Fotos apagadas da galeria.
    case deleted(Int)
    /// Não deu para mudar a galeria (álbum, favoritas, apagar).
    case libraryFailed

    /// Texto da cápsula, também lido pelo VoiceOver.
    var text: LocalizedStringResource{
        switch self {
        case .saved(let count):
            count == 1 ? "Copy saved to your library" : "Copies saved to your library"
        case .failed:
            "Couldn't export the photos"
        case .movedHere(let count):
            count == 1 ? "Photo moved here" : "\(count) photos moved here"
        case .addedToAlbum(let title):
            "Added to “\(title)” in Photos"
        case .favorited:
            "Added to Favorites"
        case .deleted(let count):
            "\(count) photos deleted from your library"
        case .libraryFailed:
            "Couldn't update your library"
        }
    }

    var symbol: String{
        switch self {
        case .saved, .movedHere, .addedToAlbum: "checkmark.circle.fill"
        case .favorited: "heart.fill"
        case .deleted: "trash.fill"
        case .failed, .libraryFailed: "exclamationmark.triangle.fill"
        }
    }
}

enum PhotoExport {
    /// Prepara os arquivos das fotos e abre a folha de compartilhamento (Instagram, editores, AirDrop…).
    /// Devolve um aviso só se não deu certo.
    @MainActor static func share(_ assetIDs: [String]) async -> PhotoNotice? {
        let files = await PhotoLibrary.exportFiles(for: assetIDs)
        guard !files.isEmpty else { return .failed }
        ShareSheet.present(files)
        return nil
    }

    /// Salva na galeria uma cópia de cada foto com a data de hoje.
    static func saveCopies(_ assetIDs: [String]) async -> PhotoNotice {
        let saved = (try? await PhotoLibrary.saveCopies(of: assetIDs)) ?? 0
        return saved > 0 ? .saved(saved) : .failed
    }
}

/// Estado da exportação de uma tela (catálogo ou resumo): enquanto prepara as fotos e o aviso
/// do resultado. As duas telas usam o mesmo, em vez de cada uma repetir o fluxo.
@MainActor @Observable
final class PhotoExporter {
    /// Preparando arquivos: mostra o "Preparando fotos…" na cápsula.
    private(set) var isExporting = false
    /// Mudando a galeria (álbum, favoritas, apagar). É rápido: não mostra a cápsula de espera.
    private(set) var isUpdatingLibrary = false
    /// Alguma ação em andamento: os botões ficam desligados.
    var isBusy: Bool { isExporting || isUpdatingLibrary }
    /// Aviso na cápsula do topo. A tela também pode pôr os dela aqui (ex.: fotos movidas).
    var notice: PhotoNotice?

    /// Prepara os arquivos das fotos e abre a folha de compartilhamento.
    func share(_ assetIDs: [String]) {
        run(assetIDs) { await PhotoExport.share($0) }
    }

    /// Salva na galeria uma cópia de cada foto com a data de hoje.
    func saveCopies(_ assetIDs: [String]) {
        run(assetIDs) { await PhotoExport.saveCopies($0) }
    }

    /// Põe as fotos no álbum do catálogo no app Fotos (cria o álbum na primeira vez).
    func addToAlbum(_ assetIDs: [String], catalog: CatalogModel) {
        guard !isBusy, !assetIDs.isEmpty else { return }
        isUpdatingLibrary = true
        let title = catalog.title
        let albumID = catalog.photosAlbumID
        Task {
            defer { isUpdatingLibrary = false }
            do {
                catalog.photosAlbumID = try await PhotoLibrary.addToAlbum(assetIDs, albumID: albumID, title: title)
                notice = .addedToAlbum(title)
            } catch {
                print("Erro ao pôr as fotos no álbum: \(error.localizedDescription)")
                notice = .libraryFailed
            }
        }
    }

    /// Marca as fotos como favoritas no app Fotos.
    func favorite(_ assetIDs: [String]) {
        guard !isBusy, !assetIDs.isEmpty else { return }
        isUpdatingLibrary = true
        Task {
            defer { isUpdatingLibrary = false }
            do {
                try await PhotoLibrary.favorite(assetIDs)
                notice = .favorited
            } catch {
                print("Erro ao favoritar: \(error.localizedDescription)")
                notice = .libraryFailed
            }
        }
    }

    /// Apaga as fotos da galeria (o iOS confirma antes). `onDeleted` recebe as que saíram de verdade.
    func deleteFromLibrary(_ assetIDs: [String], onDeleted: @escaping ([String]) -> Void) {
        guard !isBusy, !assetIDs.isEmpty else { return }
        isUpdatingLibrary = true
        Task {
            defer { isUpdatingLibrary = false }
            do {
                let deleted = try await PhotoLibrary.delete(assetIDs)
                guard !deleted.isEmpty else { return } // cancelou no aviso do sistema
                onDeleted(deleted)
                notice = .deleted(deleted.count)
            } catch {
                print("Erro ao apagar da galeria: \(error.localizedDescription)")
                notice = .libraryFailed
            }
        }
    }

    /// Uma exportação por vez; o aviso só aparece se houver algo a dizer.
    private func run(_ assetIDs: [String], _ work: @escaping ([String]) async -> PhotoNotice?) {
        guard !isBusy, !assetIDs.isEmpty else { return }
        isExporting = true
        Task {
            let result = await work(assetIDs)
            isExporting = false
            if let result { notice = result }
        }
    }
}

/// Botões de um menu para levar fotos para fora do app: compartilhar, salvar cópia, pôr no álbum
/// do catálogo no app Fotos e favoritar. Para as escolhidas ("Compartilhar fotos escolhidas") ou
/// para quaisquer fotos ("Compartilhar": uma foto, as selecionadas…).
struct ExportButtons: View {
    enum Subject { case chosen, plain }

    let assetIDs: [String]
    let exporter: PhotoExporter
    var subject: Subject = .chosen
    /// Catálogo do álbum no app Fotos. Sem ele (uma foto só), o botão do álbum fica de fora.
    var album: CatalogModel? = nil

    var body: some View {
        Group {
            Button(shareTitle, systemImage: "square.and.arrow.up") { exporter.share(assetIDs) }
            Button(saveTitle, systemImage: "square.and.arrow.down") { exporter.saveCopies(assetIDs) }
            // Sem duplicar fotos na galeria: o álbum e o coração do Fotos só apontam para as originais.
            // Com álbum, os dois ficam num submenu (o menu do catálogo já é comprido); sem ele
            // (uma foto só), "Favoritas" sozinho não precisa de submenu.
            if let album {
                Menu("Add to Photos", systemImage: "rectangle.stack.badge.plus") {
                    Button(String(localized: "Album “\(album.title)”"), systemImage: "rectangle.stack") {
                        exporter.addToAlbum(assetIDs, catalog: album)
                    }
                    Button("Favorites", systemImage: "heart") { exporter.favorite(assetIDs) }
                }
            } else {
                Button("Add to Favorites", systemImage: "heart") { exporter.favorite(assetIDs) }
            }
        }
        .disabled(assetIDs.isEmpty || exporter.isBusy)
    }

    private var shareTitle: LocalizedStringKey {
        switch subject {
        case .plain: "Share"
        case .chosen: assetIDs.count == 1 ? "Share chosen photo" : "Share chosen photos"
        }
    }

    private var saveTitle: LocalizedStringKey {
        assetIDs.count == 1 ? "Save a copy to your library" : "Save copies to your library"
    }
}

/// Cápsula no topo: "Preparando…" enquanto as fotos carregam, depois o resultado.
/// O aviso vibra, é anunciado ao VoiceOver e some sozinho.
struct PhotoNoticeOverlay: ViewModifier {
    let exporter: PhotoExporter

    private var isWorking: Bool { exporter.isExporting }
    private var notice: PhotoNotice? { exporter.notice }

    func body(content: Content) -> some View{
        content
            .overlay(alignment: .top){ capsule }
            .animation(.smooth(duration: 0.3), value: isWorking)
            .animation(.smooth(duration: 0.3), value: notice)
            .sensoryFeedback(trigger: notice){ _, new in
                switch new {
                case .saved?, .movedHere?, .addedToAlbum?, .favorited?, .deleted?: .success
                case .failed?, .libraryFailed?: .error
                case nil: nil
                }
            }
            .onChange(of: notice){ _, new in
                if let new { AccessibilityNotification.Announcement(String(localized: new.text)).post() }
            }
            // Some depois de um tempo. Se outro aviso chegar antes, a contagem recomeça.
            .task(id: notice){
                guard notice != nil, (try? await Task.sleep(for: .seconds(2.5))) != nil else { return }
                exporter.notice = nil
            }
    }

    @ViewBuilder private var capsule: some View{
        if isWorking || notice != nil {
            Group{
                if isWorking {
                    HStack(spacing: 8){
                        ProgressView()
                        Text("Preparing photos…")
                    }
                } else if let notice {
                    Label{ Text(notice.text) } icon: { Image(systemName: notice.symbol) }
                }
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: Capsule())
            .shadow(color: .black.opacity(0.12), radius: 8, y: 2)
            .padding(.top, 8)
            .transition(.move(edge: .top).combined(with: .opacity))
            .allowsHitTesting(false)
        }
    }
}

/// Confirmação de apagar fotos da galeria (as descartadas). Depois que o iOS confirma também,
/// as fotos saem de todos os catálogos, já que não existem mais.
struct DeleteFromLibraryDialog: ViewModifier {
    /// Fotos a apagar. Não vazio = a confirmação está aberta.
    @Binding var assetIDs: [String]
    let exporter: PhotoExporter
    /// Chamado depois que as fotos saíram dos catálogos.
    var onDeleted: () -> Void = {}
    @Environment(\.modelContext) private var context

    func body(content: Content) -> some View {
        content.confirmationDialog(Text("Delete \(assetIDs.count) photos from your library?"),
                                   isPresented: Binding(get: { !assetIDs.isEmpty },
                                                        set: { if !$0 { assetIDs = [] } }),
                                   titleVisibility: .visible,
                                   presenting: assetIDs){ ids in
            Button("Delete from library", role: .destructive){
                exporter.deleteFromLibrary(ids){ deleted in
                    Photo.removeEverywhere(deleted, in: context)
                    onDeleted()
                }
            }
        } message: { _ in
            Text("They'll move to Recently Deleted in the Photos app and leave every catalog they're in.")
        }
    }
}

extension View {
    func deleteFromLibraryDialog(_ assetIDs: Binding<[String]>, exporter: PhotoExporter,
                                 onDeleted: @escaping () -> Void = {}) -> some View {
        modifier(DeleteFromLibraryDialog(assetIDs: assetIDs, exporter: exporter, onDeleted: onDeleted))
    }
}
