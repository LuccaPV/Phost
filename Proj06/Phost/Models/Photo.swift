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
