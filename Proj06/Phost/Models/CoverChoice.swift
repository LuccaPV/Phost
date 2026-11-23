//
//  CoverChoice.swift
//  Phost
//

import Foundation

/// O que está na capa de um catálogo.
enum CoverChoice: Equatable {
    /// Miniatura JPEG de uma foto.
    case image(Data)
    /// Shader animado (`CoverPreset.id`).
    case preset(String)
    /// Clipe de até 3 s que toca em loop, com o primeiro quadro como pôster.
    case video(URL, poster: Data?)
}

extension CatalogModel {
    var cover: CoverChoice? {
        if let id = coverPresetID { return .preset(id) }
        if let file = coverVideoFile { return .video(CoverStorage.url(for: file), poster: imageShown) }
        if let data = imageShown { return .image(data) }
        return nil
    }

    /// Troca a capa. Se ela for um clipe novo, ele é movido para a pasta de capas;
    /// o clipe antigo, se não for mais usado, é apagado.
    func setCover(_ cover: CoverChoice) throws {
        let oldVideo = coverVideoFile
        switch cover {
        case .image(let data):
            imageShown = data
            coverPresetID = nil
            coverVideoFile = nil
        case .preset(let id):
            imageShown = nil
            coverPresetID = id
            coverVideoFile = nil
        case .video(let url, let poster):
            coverVideoFile = try CoverStorage.keep(url)
            imageShown = poster
            coverPresetID = nil
        }
        if let oldVideo, oldVideo != coverVideoFile {
            CoverStorage.remove(oldVideo)
        }
    }
}
