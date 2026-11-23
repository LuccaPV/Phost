//
//  AssetImage.swift
//  Phost
//

import SwiftUI

/// Mostra uma foto da galeria a partir do `localIdentifier`, preenchendo o espaço disponível.
struct AssetImage: View {
    let assetID: String
    /// Tamanho aproximado em pontos em que a imagem vai aparecer.
    var pointSize: CGSize = CGSize(width: 150, height: 150)

    @Environment(\.displayScale) private var displayScale
    @State private var image: UIImage?
    @State private var isMissing = false

    var body: some View {
        Rectangle()
            .foregroundStyle(.complementar)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else if isMissing {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Foto não encontrada na galeria")
                } else {
                    ProgressView()
                }
            }
            .clipped()
            .task(id: assetID) {
                let pixels = CGSize(width: pointSize.width * displayScale, height: pointSize.height * displayScale)
                image = await PhotoLibrary.image(for: assetID, targetSize: pixels)
                isMissing = image == nil
            }
    }
}
