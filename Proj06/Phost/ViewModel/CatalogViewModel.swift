//
//  CatalogViewModel.swift
//  Phost
//
//  Created by Lucca Pivoto on 22/07/25.
//

import SwiftUI
import PhotosUI

/// Estado da tela de criação/edição de catálogo.
@MainActor
final class CatalogViewModel: ObservableObject {
    @Published var catalogTitle: String = ""
    @Published var selectedPickerImage: PhotosPickerItem? = nil {
        didSet { loadCover(from: selectedPickerImage) }
    }
    @Published var cover: CoverChoice? = nil
    /// Foto ou vídeo da galeria do usuário. Fica na fileira de capas mesmo depois de ele
    /// escolher uma capa pronta, para dar para voltar a ela.
    @Published var customCover: CoverChoice? = nil
    /// Verdadeiro enquanto a foto/vídeo escolhido está sendo preparado.
    @Published var isLoadingCover = false
    @Published var coverError: String? = nil

    // MARK: Fotos iniciais (só ao criar)

    /// De onde vêm as fotos do catálogo novo.
    @Published var photoSource: StartingPhotos = .none { didSet { refreshStartingPhotos() } }
    @Published var sourceAlbum: PhotoLibrary.Album? = nil {
        didSet {
            // Sem nome ainda: o catálogo herda o nome do álbum.
            if let sourceAlbum, catalogTitle.trimmingCharacters(in: .whitespaces).isEmpty {
                catalogTitle = String(sourceAlbum.title.prefix(20))
            }
            refreshStartingPhotos()
        }
    }
    /// Período: começa na última semana.
    @Published var sourceStart: Date = Calendar.current.date(byAdding: .day, value: -6, to: .now) ?? .now {
        didSet {
            if sourceEnd < sourceStart { sourceEnd = sourceStart }
            refreshStartingPhotos()
        }
    }
    @Published var sourceEnd: Date = .now { didSet { refreshStartingPhotos() } }
    /// Fotos que entram no catálogo ao criar, da mais antiga para a mais nova.
    @Published private(set) var startingPhotoIDs: [String] = []
    /// A pessoa não deu acesso à galeria: álbum e período não funcionam.
    @Published private(set) var libraryDenied = false
    private var refreshTask: Task<Void, Never>?

    private func refreshStartingPhotos() {
        refreshTask?.cancel()
        let source = photoSource
        let album = sourceAlbum
        let start = sourceStart
        let end = sourceEnd
        refreshTask = Task {
            guard source != .none else { startingPhotoIDs = []; return }
            let allowed = await PhotoLibrary.requestAccess()
            guard !Task.isCancelled else { return }
            libraryDenied = !allowed
            guard allowed else { startingPhotoIDs = []; return }
            let ids: [String] = await Task.detached {
                switch source {
                case .album: album.map { PhotoLibrary.imageIDs(inAlbum: $0.id) } ?? []
                case .dates: PhotoLibrary.imageIDs(from: start, to: end)
                case .none: []
                }
            }.value
            guard !Task.isCancelled else { return }
            startingPhotoIDs = ids
        }
    }

    /// Passe um catálogo para começar com o título e a capa dele (edição).
    /// Catálogo novo já começa com uma capa pronta (sorteada): escolher capa é opcional,
    /// e cada catálogo novo ganha uma cara diferente.
    init(catalog: CatalogModel? = nil) {
        catalogTitle = catalog?.title ?? ""
        if let catalog {
            cover = catalog.cover
        } else if let preset = CoverPreset.all.randomElement() {
            cover = .preset(preset.id)
        }
        if case .preset? = cover {} else { customCover = cover }
    }

    func chooseCustom() {
        if let customCover { cover = customCover }
    }

    func choosePreset(_ preset: CoverPreset) {
        cover = .preset(preset.id)
    }

    private func loadCover(from item: PhotosPickerItem?) {
        guard let item else { return }
        let isVideo = item.supportedContentTypes.contains { $0.conforms(to: .movie) }
        Task {
            isLoadingCover = true
            defer { isLoadingCover = false }
            do {
                if isVideo {
                    guard let movie = try await item.loadTransferable(type: PickedMovie.self) else { return }
                    defer { try? FileManager.default.removeItem(at: movie.url) } // o vídeo inteiro não fica
                    let (clip, poster) = try await CoverStorage.makeClip(from: movie.url)
                    cover = .video(clip, poster: poster)
                    customCover = cover
                } else {
                    guard let data = try await item.loadTransferable(type: Data.self) else { return }
                    // Decodificar e reduzir a foto é pesado: faz fora da main thread.
                    if let thumbnail = await Task.detached(operation: { PhotoLibrary.thumbnailData(from: data) }).value {
                        cover = .image(thumbnail)
                        customCover = cover
                    }
                }
            } catch {
                print("Erro ao carregar a capa: \(error.localizedDescription)")
                coverError = String(localized: "Couldn't use this file as a cover.")
            }
        }
    }
}
