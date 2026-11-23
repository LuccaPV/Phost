//
//  PhotoLibrary.swift
//  Phost
//

import Photos
import UIKit

/// Acesso às fotos da galeria a partir do `localIdentifier` salvo em `Photo.assetID`.
enum PhotoLibrary {
    private static let manager = PHCachingImageManager()

    /// Pede (ou confere) a permissão de leitura da galeria.
    /// Retorna `true` para acesso total ou limitado.
    static func requestAccess() async -> Bool {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        return status == .authorized || status == .limited
    }

    /// Carrega a imagem da galeria no tamanho pedido (em pixels).
    /// Retorna `nil` se a foto foi apagada, não está acessível ou não pôde ser baixada do iCloud.
    static func image(for assetID: String, targetSize: CGSize) async -> UIImage? {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetID], options: nil).firstObject else {
            return nil
        }
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat // chama o handler uma vez só
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true     // fotos que só estão no iCloud

        return await withCheckedContinuation { continuation in
            manager.requestImage(for: asset, targetSize: targetSize, contentMode: .aspectFill, options: options) { image, _ in
                continuation.resume(returning: image)
            }
        }
    }

    /// Gera um JPEG pequeno a partir dos bytes da imagem, para usar como capa do catálogo.
    static func thumbnailData(from data: Data, maxSide: CGFloat = 400) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.8) { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
