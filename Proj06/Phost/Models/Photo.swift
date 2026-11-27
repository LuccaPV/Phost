//
//  Photo.swift
//  Phost
//

import Foundation
import SwiftData

/// Uma foto dentro de um catálogo. Guarda só o `localIdentifier` do PHAsset;
/// a imagem em si continua na galeria do usuário.
@Model
final class Photo {
    var assetID: String
    var addedAt: Date = Date.now
    /// Resultado do swipe: `true` = keep, `false` = nope, `nil` = ainda não decidida.
    var isKept: Bool? = nil
    var catalog: CatalogModel?

    init(assetID: String) {
        self.assetID = assetID
    }
}

extension Photo {
    /// Tira as fotos de todos os catálogos (foram apagadas da galeria, então não existem mais).
    static func removeEverywhere(_ assetIDs: [String], in context: ModelContext) {
        guard !assetIDs.isEmpty else { return }
        let ids = assetIDs
        let descriptor = FetchDescriptor<Photo>(predicate: #Predicate { ids.contains($0.assetID) })
        do {
            for photo in try context.fetch(descriptor) {
                photo.catalog?.photos.removeAll { $0 == photo }
                context.delete(photo)
            }
            try context.save()
        } catch {
            print("Erro ao tirar as fotos apagadas dos catálogos: \(error.localizedDescription)")
        }
    }
}
