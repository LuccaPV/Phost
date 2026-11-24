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
    /// Verdadeiro enquanto a foto/vídeo escolhido está sendo preparado.
    @Published var isLoadingCover = false
    @Published var coverError: String? = nil

    /// Passe um catálogo para começar com o título e a capa dele (edição).
    init(catalog: CatalogModel? = nil) {
        catalogTitle = catalog?.title ?? ""
        cover = catalog?.cover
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
                } else {
                    guard let data = try await item.loadTransferable(type: Data.self) else { return }
                    // Decodificar e reduzir a foto é pesado: faz fora da main thread.
                    if let thumbnail = await Task.detached(operation: { PhotoLibrary.thumbnailData(from: data) }).value {
                        cover = .image(thumbnail)
                    }
                }
            } catch {
                print("Erro ao carregar a capa: \(error.localizedDescription)")
                coverError = String(localized: "Couldn't use this file as a cover.")
            }
        }
    }
}
