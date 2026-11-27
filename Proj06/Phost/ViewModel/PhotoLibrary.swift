//
//  PhotoLibrary.swift
//  Phost
//

import Photos
import ImageIO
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

    /// O usuário deu acesso só a algumas fotos (acesso limitado).
    static var isLimited: Bool {
        PHPhotoLibrary.authorizationStatus(for: .readWrite) == .limited
    }

    /// IDs que a galeria não devolve mais: a foto foi apagada ou, no acesso limitado, não está
    /// entre as liberadas para o app. Só lê os metadados (rápido).
    static func missingIDs(in assetIDs: [String]) -> Set<String> {
        guard !assetIDs.isEmpty else { return [] }
        var found = Set<String>()
        PHAsset.fetchAssets(withLocalIdentifiers: assetIDs, options: nil).enumerateObjects { asset, _, _ in
            found.insert(asset.localIdentifier)
        }
        return Set(assetIDs).subtracting(found)
    }

    /// Abre a tela do sistema para escolher quais fotos o app pode ver (acesso limitado).
    /// `onDone` roda quando ela fecha.
    @MainActor static func presentLimitedPicker(onDone: @escaping @MainActor () -> Void) {
        guard let top = topViewController() else { return }
        PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: top) { _ in
            Task { @MainActor in onDone() }
        }
    }

    @MainActor static func topViewController() -> UIViewController? {
        guard let window = UIApplication.shared.connectedScenes
                .compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first,
              var top = window.rootViewController else { return nil }
        while let presented = top.presentedViewController { top = presented }
        return top
    }

    // MARK: Mudar a galeria

    /// Põe as fotos num álbum do app Fotos. Usa o álbum `albumID` se ele ainda existir; senão cria
    /// um com `title`. Fotos que já estão no álbum não entram de novo. Devolve o ID do álbum.
    static func addToAlbum(_ assetIDs: [String], albumID: String?, title: String) async throws -> String {
        let existing = albumID.flatMap {
            PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: [$0], options: nil).firstObject
        }
        var inAlbum = Set<String>()
        if let existing {
            PHAsset.fetchAssets(in: existing, options: nil).enumerateObjects { asset, _, _ in
                inAlbum.insert(asset.localIdentifier)
            }
        }
        let adding = assets(for: assetIDs.filter { !inAlbum.contains($0) })
        let created = CreatedAlbum()
        try await PHPhotoLibrary.shared().performChanges {
            let request: PHAssetCollectionChangeRequest?
            if let existing {
                request = PHAssetCollectionChangeRequest(for: existing)
            } else {
                let creation = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: title)
                created.id = creation.placeholderForCreatedAssetCollection.localIdentifier
                request = creation
            }
            if !adding.isEmpty { request?.addAssets(adding as NSArray) }
        }
        return existing?.localIdentifier ?? created.id ?? ""
    }

    /// Guarda o ID do álbum criado dentro do bloco de mudanças da galeria.
    private final class CreatedAlbum: @unchecked Sendable { var id: String? }

    /// Marca as fotos como favoritas no app Fotos (o coração).
    static func favorite(_ assetIDs: [String]) async throws {
        let targets = assets(for: assetIDs).filter { !$0.isFavorite }
        guard !targets.isEmpty else { return }
        try await PHPhotoLibrary.shared().performChanges {
            for asset in targets { PHAssetChangeRequest(for: asset).isFavorite = true }
        }
    }

    /// Apaga as fotos da galeria. O iOS pede confirmação e elas vão para "Apagados Recentemente".
    /// Devolve os IDs apagados; vazio se a pessoa cancelou no aviso do sistema.
    static func delete(_ assetIDs: [String]) async throws -> [String] {
        let targets = assets(for: assetIDs)
        guard !targets.isEmpty else { return [] }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(targets as NSArray)
            }
        } catch let error as PHPhotosError where error.code == .userCancelled {
            return []
        }
        return targets.map(\.localIdentifier)
    }

    // MARK: Começar um catálogo pela galeria

    /// Um álbum do app Fotos que pode virar catálogo.
    struct Album: Identifiable, Hashable {
        let id: String
        let title: String
        let count: Int
        /// Foto mais recente do álbum, para a miniatura.
        let coverID: String?
    }

    private static func imageOptions() -> PHFetchOptions {
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        return options
    }

    /// Álbuns com fotos: alguns inteligentes do Fotos (Favoritas, Selfies…) e depois os do usuário.
    static func albums() -> [Album] {
        var result: [Album] = []
        let smart: [PHAssetCollectionSubtype] = [.smartAlbumFavorites, .smartAlbumRecentlyAdded,
                                                 .smartAlbumSelfPortraits, .smartAlbumDepthEffect,
                                                 .smartAlbumScreenshots]
        func append(_ collection: PHAssetCollection) {
            let photos = PHAsset.fetchAssets(in: collection, options: imageOptions())
            guard photos.count > 0 else { return }
            result.append(Album(id: collection.localIdentifier,
                                title: collection.localizedTitle ?? "",
                                count: photos.count,
                                coverID: photos.lastObject?.localIdentifier))
        }
        for subtype in smart {
            PHAssetCollection.fetchAssetCollections(with: .smartAlbum, subtype: subtype, options: nil)
                .enumerateObjects { collection, _, _ in append(collection) }
        }
        PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: nil)
            .enumerateObjects { collection, _, _ in append(collection) }
        return result
    }

    /// Fotos de um álbum, da mais antiga para a mais nova.
    static func imageIDs(inAlbum albumID: String) -> [String] {
        guard let album = PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: [albumID], options: nil).firstObject
        else { return [] }
        var ids: [String] = []
        PHAsset.fetchAssets(in: album, options: imageOptions()).enumerateObjects { asset, _, _ in
            ids.append(asset.localIdentifier)
        }
        return ids
    }

    /// Fotos tiradas entre os dois dias (inclusive), da mais antiga para a mais nova.
    static func imageIDs(from start: Date, to end: Date) -> [String] {
        let calendar = Calendar.current
        let first = calendar.startOfDay(for: min(start, end))
        guard let afterLast = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: max(start, end)))
        else { return [] }
        let options = imageOptions()
        options.predicate = NSPredicate(format: "mediaType == %d AND creationDate >= %@ AND creationDate < %@",
                                        PHAssetMediaType.image.rawValue, first as NSDate, afterLast as NSDate)
        var ids: [String] = []
        PHAsset.fetchAssets(with: options).enumerateObjects { asset, _, _ in
            ids.append(asset.localIdentifier)
        }
        return ids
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

    /// Gera o JPEG da capa do catálogo a partir dos bytes da foto.
    /// 1200 px no lado maior: a capa aparece com até ~320 pt de largura (a 3x, 960 px), então fica
    /// nítida em qualquer lugar sem guardar a foto inteira. Antes eram 400 px, e a capa saía borrada.
    /// O ImageIO reduz direto do arquivo (sem abrir a foto de 12 MP inteira na memória) e já aplica
    /// a orientação da câmera.
    static func thumbnailData(from data: Data, maxSide: CGFloat = 1200) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSide,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image).jpegData(compressionQuality: 0.85)
    }
}
