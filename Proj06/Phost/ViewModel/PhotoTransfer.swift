//
//  PhotoTransfer.swift
//  Phost
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Mover fotos de um catálogo para outro arrastando: segura as fotos com um dedo, navega com o outro
/// (voltar, abrir outro catálogo) e solta no catálogo de destino, na Home ou dentro dele.
@MainActor
enum PhotoTransfer {
    /// Tipo interno do arrasto: só o próprio Phost entende (`ownProcess`), outros apps não recebem nada.
    static let type = UTType(exportedAs: "br.com.phost.photo-ids")

    struct Drag {
        let source: PersistentIdentifier
        let assetIDs: [String]
    }

    /// O arrasto em andamento. Fica aqui, e não na tela de origem, porque ela pode fechar
    /// no meio do arrasto (quando a pessoa volta para a Home com o outro dedo).
    private static var current: Drag?

    /// Item entregue ao sistema quando o arrasto começa.
    static func provider(from source: CatalogModel, assetIDs: [String]) -> NSItemProvider {
        current = Drag(source: source.persistentModelID, assetIDs: assetIDs)
        let provider = NSItemProvider()
        provider.registerDataRepresentation(forTypeIdentifier: type.identifier, visibility: .ownProcess){ completion in
            completion(Data(assetIDs.joined(separator: "\n").utf8), nil)
            return nil
        }
        return provider
    }

    /// Só aceita fotos vindas de outro catálogo.
    static func canDrop(on target: CatalogModel) -> Bool {
        guard let current else { return false }
        return current.source != target.persistentModelID
    }

    /// Move as fotos arrastadas para `target`, cada uma com a marcação que tinha (✓, ✗ ou nenhuma).
    /// Elas saem do catálogo de origem. Uma foto que já estava no destino não é duplicada.
    /// Devolve quantas fotos foram movidas.
    static func drop(on target: CatalogModel, context: ModelContext) -> Int {
        guard let drag = current, drag.source != target.persistentModelID,
              let source = context.model(for: drag.source) as? CatalogModel else { return 0 }
        current = nil

        let moving = Set(drag.assetIDs)
        let photos = source.photos.filter { moving.contains($0.assetID) }
        var inTarget = Dictionary(target.photos.map { ($0.assetID, $0) }, uniquingKeysWith: { first, _ in first })
        for photo in photos {
            if let existing = inTarget[photo.assetID] {
                // Já estava lá: só leva a marcação, se lá ela ainda não tinha uma.
                if existing.isKept == nil { existing.isKept = photo.isKept }
            } else {
                let moved = Photo(assetID: photo.assetID)
                moved.isKept = photo.isKept
                target.photos.append(moved)
                inTarget[photo.assetID] = moved
            }
        }
        source.photos.removeAll { moving.contains($0.assetID) }
        photos.forEach(context.delete)
        try? context.save()
        return photos.count
    }
}

/// Destino de soltar fotos: um catálogo na Home ou a tela de dentro de um catálogo.
struct PhotoDropDelegate: DropDelegate {
    let target: CatalogModel
    let context: ModelContext
    /// O dedo entrou ou saiu de cima do destino (para destacar).
    var onTargeted: (Bool) -> Void = { _ in }
    /// Quantas fotos foram movidas.
    var onDrop: (Int) -> Void = { _ in }

    /// Aceita olhar o arrasto mesmo no catálogo de origem, para poder mostrar o 🚫 ali.
    func validateDrop(info: DropInfo) -> Bool {
        info.hasItemsConforming(to: [PhotoTransfer.type])
    }

    func dropEntered(info: DropInfo) { onTargeted(PhotoTransfer.canDrop(on: target)) }
    func dropExited(info: DropInfo) { onTargeted(false) }
    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: PhotoTransfer.canDrop(on: target) ? .move : .forbidden)
    }

    func performDrop(info: DropInfo) -> Bool {
        onTargeted(false)
        guard PhotoTransfer.canDrop(on: target) else { return false }
        let moved = PhotoTransfer.drop(on: target, context: context)
        onDrop(moved)
        return moved > 0
    }
}

/// Área onde não dá para soltar fotos (a Home fora das capas): o arrasto mostra o 🚫.
/// Sem ela, depois de passar por cima de uma capa o ícone continuava dizendo que dava para soltar.
struct NoDropArea: DropDelegate {
    func validateDrop(info: DropInfo) -> Bool { info.hasItemsConforming(to: [PhotoTransfer.type]) }
    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .forbidden) }
    func performDrop(info: DropInfo) -> Bool { false }
}
