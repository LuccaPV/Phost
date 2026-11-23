//
//  CatalogModel.swift
//  Phost
//
//  Created by Lucca Pivoto on 22/07/25.
//
import Foundation
import SwiftData

@Model
final class CatalogModel {
    var title: String
    /// Miniatura pequena (JPEG) da capa, guardada no app para a home abrir rápido
    /// mesmo sem acesso à galeria.
    var imageShown: Data?
    /// As fotos do catálogo. Guardam só a referência para a galeria, não a imagem.
    @Relationship(deleteRule: .cascade, inverse: \Photo.catalog)
    var photos: [Photo] = []

    init(title: String, imageShown: Data?) {
        self.title = title
        self.imageShown = imageShown
    }

    /// Relacionamentos no SwiftData não têm ordem garantida, então ordenamos pela data em que foram adicionadas.
    var sortedPhotos: [Photo] {
        photos.sorted { $0.addedAt < $1.addedAt }
    }
}
