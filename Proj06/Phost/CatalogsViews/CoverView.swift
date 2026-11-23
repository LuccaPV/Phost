//
//  CoverView.swift
//  Phost
//

import SwiftUI
import AVFoundation

/// Mostra a capa de um catálogo, seja foto, preset animado ou vídeo em loop.
/// Quem usa define o tamanho e o recorte.
struct CoverView: View {
    let cover: CoverChoice?

    var body: some View {
        switch cover {
        case .image(let data):
            Image(uiImage: UIImage(data: data) ?? UIImage())
                .resizable()
                .scaledToFill()
        case .preset(let id):
            if let preset = CoverPreset.find(id) {
                ShaderCover(preset: preset)
            } else {
                Rectangle().foregroundStyle(.complementar)
            }
        case .video(let url, let poster):
            LoopingVideo(url: url, poster: poster)
                .id(url) // vídeo novo = player novo
        case nil:
            Rectangle().foregroundStyle(.complementar)
        }
    }
}

/// Clipe mudo tocando em loop. Com "Reduzir movimento" ligado, mostra só o primeiro quadro.
struct LoopingVideo: View {
    let url: URL
    let poster: Data?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack{
            // O pôster aparece enquanto o vídeo carrega (e no lugar dele, se o movimento estiver reduzido).
            if let poster, let image = UIImage(data: poster) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle().foregroundStyle(.complementar)
            }
            if !reduceMotion {
                PlayerLayerView(url: url)
            }
        }
    }
}

private struct PlayerLayerView: UIViewRepresentable {
    let url: URL

    final class PlayerUIView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
        var looper: AVPlayerLooper?
    }

    func makeUIView(context: Context) -> PlayerUIView {
        let view = PlayerUIView()
        let player = AVQueuePlayer()
        player.isMuted = true
        player.preventsDisplaySleepDuringVideoPlayback = false
        // O clipe já tem no máximo 3 s; o looper só reinicia quando ele acaba.
        view.looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspectFill
        view.backgroundColor = .clear
        player.play()
        return view
    }

    func updateUIView(_ uiView: PlayerUIView, context: Context) {}

    static func dismantleUIView(_ uiView: PlayerUIView, coordinator: ()) {
        uiView.playerLayer.player?.pause()
        uiView.looper?.disableLooping()
        uiView.looper = nil
    }
}
