//
//  PhotoLibrary.swift
//  Phost
//

import Photos
import UIKit
import UniformTypeIdentifiers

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
            // `.aspectFit` num quadrado do maior lado: a foto chega INTEIRA (o `.aspectFill` podia
            // devolver a imagem já recortada no formato pedido) e com resolução suficiente para preencher.
            let side = max(targetSize.width, targetSize.height)
            manager.requestImage(for: asset, targetSize: CGSize(width: side, height: side), contentMode: .aspectFit, options: options) { image, _ in
                continuation.resume(returning: image)
            }
        }
    }

    /// Proporção (altura ÷ largura) de cada foto, numa busca só na galeria. Só lê as dimensões.
    /// Fotos que não estão mais na galeria ficam de fora do dicionário.
    static func aspectRatios(for assetIDs: [String]) -> [String: CGFloat] {
        var ratios: [String: CGFloat] = [:]
        PHAsset.fetchAssets(withLocalIdentifiers: assetIDs, options: nil).enumerateObjects { asset, _, _ in
            guard asset.pixelWidth > 0, asset.pixelHeight > 0 else { return }
            ratios[asset.localIdentifier] = CGFloat(asset.pixelHeight) / CGFloat(asset.pixelWidth)
        }
        return ratios
    }

    /// Maior tamanho com a proporção da foto que cabe em `box`. Só lê as dimensões na galeria
    /// (rápido, sem carregar a imagem). Se a foto não for encontrada, devolve um quadrado.
    static func fittedSize(for assetID: String, in box: CGSize) -> CGSize {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetID], options: nil).firstObject,
              asset.pixelWidth > 0, asset.pixelHeight > 0 else {
            let side = min(box.width, box.height)
            return CGSize(width: side, height: side)
        }
        let ratio = CGFloat(asset.pixelWidth) / CGFloat(asset.pixelHeight)
        return ratio > box.width / box.height
            ? CGSize(width: box.width, height: box.width / ratio)
            : CGSize(width: box.height * ratio, height: box.height)
    }

    /// Brilho médio (0 = preto, 1 = branco) das bordas da foto, que é onde a moldura encosta.
    /// Usado para trocar a moldura das escolhidas por cinza quando ela sumiria contra a foto.
    static func edgeLuminance(for assetID: String) async -> Double? {
        guard let cgImage = await image(for: assetID, targetSize: CGSize(width: 32, height: 32))?.cgImage else {
            return nil
        }
        let side = 16
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let drew = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: side, height: side,
                                          bitsPerComponent: 8, bytesPerRow: side * 4,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drew else { return nil }
        var sum = 0.0, count = 0.0
        for y in 0..<side {
            for x in 0..<side where x == 0 || y == 0 || x == side - 1 || y == side - 1 {
                let i = (y * side + x) * 4
                sum += 0.2126 * Double(pixels[i]) + 0.7152 * Double(pixels[i + 1]) + 0.0722 * Double(pixels[i + 2])
                count += 1
            }
        }
        return sum / count / 255
    }

    // MARK: Exportar

    /// Bytes originais da foto (HEIC, JPEG, PNG…), na qualidade máxima, e o tipo deles.
    /// Baixa do iCloud se precisar.
    private static func originalData(for asset: PHAsset) async -> (data: Data, uti: String?)? {
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.version = .current          // com as edições que o usuário fez no app Fotos
        options.isNetworkAccessAllowed = true
        return await withCheckedContinuation { continuation in
            PHImageManager.default().requestImageDataAndOrientation(for: asset, options: options) { data, uti, _, _ in
                continuation.resume(returning: data.map { ($0, uti) })
            }
        }
    }

    /// Grava as fotos em arquivos temporários, com o nome original, para mandar a outros apps
    /// (Instagram, editores…) pela folha de compartilhamento. Fotos que não carregam ficam de fora.
    static func exportFiles(for assetIDs: [String]) async -> [URL] {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Export", isDirectory: true)
        try? FileManager.default.removeItem(at: folder) // apaga a exportação anterior
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        var urls: [URL] = []
        for asset in assets(for: assetIDs) {
            guard let (data, uti) = await originalData(for: asset) else { continue }
            let original = PHAssetResource.assetResources(for: asset).first?.originalFilename ?? "Photo"
            let ext = uti.flatMap { UTType($0)?.preferredFilenameExtension } ?? "jpg"
            var url = folder.appendingPathComponent((original as NSString).deletingPathExtension)
                .appendingPathExtension(ext)
            // Duas fotos com o mesmo nome (IMG_0001 de câmeras diferentes) não se sobrescrevem.
            if FileManager.default.fileExists(atPath: url.path) {
                url = folder.appendingPathComponent("\(url.deletingPathExtension().lastPathComponent)-\(urls.count + 1)")
                    .appendingPathExtension(ext)
            }
            if (try? data.write(to: url)) != nil { urls.append(url) }
        }
        return urls
    }

    /// Salva na galeria uma cópia de cada foto, com a data de agora: as cópias aparecem
    /// no fim da galeria, como fotos novas. As originais não mudam. Devolve quantas foram salvas.
    static func saveCopies(of assetIDs: [String]) async throws -> Int {
        var copies: [Data] = []
        for asset in assets(for: assetIDs) {
            if let (data, _) = await originalData(for: asset) { copies.append(data) }
        }
        guard !copies.isEmpty else { return 0 }
        let now = Date.now
        try await PHPhotoLibrary.shared().performChanges {
            for data in copies {
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, data: data, options: nil)
                request.creationDate = now
            }
        }
        return copies.count
    }

    /// Os PHAssets na mesma ordem dos IDs (a busca da galeria não garante a ordem).
    private static func assets(for assetIDs: [String]) -> [PHAsset] {
        var byID: [String: PHAsset] = [:]
        PHAsset.fetchAssets(withLocalIdentifiers: assetIDs, options: nil).enumerateObjects { asset, _, _ in
            byID[asset.localIdentifier] = asset
        }
        return assetIDs.compactMap { byID[$0] }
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
