//
//  CoverStorage.swift
//  Phost
//

import AVFoundation
import CoreTransferable
import UIKit
import UniformTypeIdentifiers

/// Clipes de vídeo usados como capa. Fica só um trecho de 3 s, sem áudio e em
/// resolução menor, não o vídeo inteiro.
enum CoverStorage {
    static let clipLength: Double = 3

    static let folder: URL = {
        let url = URL.applicationSupportDirectory.appending(path: "Covers", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    static func url(for file: String) -> URL {
        folder.appending(path: file)
    }

    /// Garante que o clipe está na pasta de capas e devolve o nome do arquivo.
    static func keep(_ clip: URL) throws -> String {
        if clip.deletingLastPathComponent().standardizedFileURL == folder.standardizedFileURL {
            return clip.lastPathComponent
        }
        let name = UUID().uuidString + ".mp4"
        try FileManager.default.moveItem(at: clip, to: url(for: name))
        return name
    }

    static func remove(_ file: String) {
        try? FileManager.default.removeItem(at: url(for: file))
    }

    enum ClipError: Error { case noVideoTrack, exportUnavailable }

    /// Corta os primeiros 3 s do vídeo (só a imagem, sem som) num arquivo temporário
    /// e tira o primeiro quadro para usar como pôster.
    static func makeClip(from source: URL) async throws -> (clip: URL, poster: Data?) {
        let asset = AVURLAsset(url: source)
        guard let videoTrack = try await asset.loadTracks(withMediaType: .video).first else {
            throw ClipError.noVideoTrack
        }
        let duration = try await asset.load(.duration)
        let range = CMTimeRange(start: .zero,
                                end: CMTimeMinimum(duration, CMTime(seconds: clipLength, preferredTimescale: 600)))

        // Composição só com a faixa de vídeo: sem áudio, o clipe não interrompe a música do usuário.
        let composition = AVMutableComposition()
        guard let track = composition.addMutableTrack(withMediaType: .video,
                                                      preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw ClipError.noVideoTrack
        }
        try track.insertTimeRange(range, of: videoTrack, at: .zero)
        track.preferredTransform = try await videoTrack.load(.preferredTransform)

        // A capa aparece com até ~320 pt de largura (960 px a 3x): 720p fica nítido e o clipe
        // de 3 s continua pequeno. Com 640x480 a capa saía borrada na tela de edição.
        guard let session = AVAssetExportSession(asset: composition, presetName: AVAssetExportPreset1280x720) else {
            throw ClipError.exportUnavailable
        }
        let clip = URL.temporaryDirectory.appending(path: UUID().uuidString + ".mp4")
        try await session.export(to: clip, as: .mp4)

        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: clip))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 1200, height: 1200)
        let poster = try? await generator.image(at: .zero).image
        return (clip, poster.flatMap { UIImage(cgImage: $0).jpegData(compressionQuality: 0.85) })
    }
}

/// Vídeo escolhido no PhotosPicker, copiado para um arquivo temporário.
struct PickedMovie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            // O arquivo recebido some depois do import; copiamos para poder ler com calma.
            let copy = URL.temporaryDirectory.appending(path: UUID().uuidString + "." + received.file.pathExtension)
            try FileManager.default.copyItem(at: received.file, to: copy)
            return PickedMovie(url: copy)
        }
    }
}
