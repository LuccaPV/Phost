//
//  CatalogViewModel.swift
//  Phost
//
//  Created by Lucca Pivoto on 22/07/25.
//

import SwiftUI
import PhotosUI

/// Estado da tela de criação de catálogo.
@MainActor
final class CatalogViewModel: ObservableObject {
    @Published var catalogTitle: String = ""
    @Published var selectedPickerImage: PhotosPickerItem? = nil {
        didSet { loadCover(from: selectedPickerImage) }
    }
    /// Miniatura da capa escolhida (JPEG pequeno), pronta para salvar no catálogo.
    @Published var coverThumbnail: Data? = nil

    var coverPreview: UIImage? {
        coverThumbnail.flatMap { UIImage(data: $0) }
    }

    private func loadCover(from item: PhotosPickerItem?) {
        guard let item else { return }
        Task {
            guard let data = try? await item.loadTransferable(type: Data.self) else { return }
            // Decodificar e reduzir a foto é pesado: faz fora da main thread.
            coverThumbnail = await Task.detached { PhotoLibrary.thumbnailData(from: data) }.value
        }
    }

    func reset() {
        catalogTitle = ""
        selectedPickerImage = nil
        coverThumbnail = nil
    }
}
