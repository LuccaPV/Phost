//
//  CoverView.swift
//  Phost
//

import SwiftUI
import AVFoundation

extension EnvironmentValues {
    /// Muda quando a biblioteca é atualizada (puxar para baixo): cada capa em vídeo ganha um
    /// player novo. Socorro para quando o vídeo trava de um jeito que tocar de novo não resolve.
    @Entry var coverVideoRefresh = 0
}

/// Mostra a capa de um catálogo, seja foto, preset animado ou vídeo em loop.
/// Quem usa define o tamanho e o recorte.
struct CoverView: View {
    let cover: CoverChoice?
    @Environment(\.coverVideoRefresh) private var videoRefresh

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
                Rectangle().fill(.fill.tertiary)
            }
        case .video(let url, let poster):
            LoopingVideo(url: url, poster: poster)
                .id("\(url.absoluteString)#\(videoRefresh)") // vídeo novo ou biblioteca atualizada = player novo
        case nil:
            Rectangle().fill(.fill.tertiary)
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
                Rectangle().fill(.fill.tertiary)
            }
            if !reduceMotion {
                PlayerLayerView(url: url)
            }
        }
    }
}

private struct PlayerLayerView: UIViewRepresentable {
    let url: URL

    /// O iOS pausa o player sozinho quando o app vai para o segundo plano (tela bloqueada, outro
    /// app) ou numa interrupção, e ninguém mandava tocar de novo: o vídeo ficava parado até o app
    /// ser reaberto. Agora ele volta a tocar quando o app volta e quando a capa reaparece na tela.
    final class PlayerUIView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
        var looper: AVPlayerLooper?

        override init(frame: CGRect) {
            super.init(frame: frame)
            NotificationCenter.default.addObserver(self, selector: #selector(resume),
                                                   name: UIApplication.didBecomeActiveNotification, object: nil)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

        /// Fora da tela (outra aba da navegação, rolou para longe) pausa; de volta, toca.
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window == nil { playerLayer.player?.pause() } else { resume() }
        }

        @objc func resume() {
            guard window != nil, looper != nil else { return }
            playerLayer.player?.play()
        }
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
