//
//  AssetImage.swift
//  Phost
//

import SwiftUI

extension EnvironmentValues {
    /// Sobe quando a pessoa libera mais fotos (acesso limitado): as `AssetImage` recarregam.
    @Entry var photoLibraryVersion = 0
}

/// Mostra uma foto da galeria a partir do `localIdentifier`.
struct AssetImage: View {
    enum Mode {
        /// Preenche o espaço e corta o que sobra.
        case fill
        /// Foto inteira, com a proporção dela; a view fica do formato da foto.
        case fit
        /// Foto inteira centralizada, e o resto do espaço preenchido por uma cópia desfocada dela.
        /// Para cartões de formato fixo: nada é cortado e não sobram faixas vazias.
        case fitOverBlur
    }

    let assetID: String
    /// Tamanho aproximado em pontos em que a imagem vai aparecer.
    var pointSize: CGSize = CGSize(width: 150, height: 150)
    var mode: Mode = .fill

    @Environment(\.displayScale) private var displayScale
    /// Muda quando o acesso à galeria muda: as fotos tentam carregar de novo.
    @Environment(\.photoLibraryVersion) private var libraryVersion
    @State private var image: UIImage?
    @State private var isMissing = false

    /// Última imagem carregada de cada foto. Uma `AssetImage` nova da mesma foto já nasce com ela:
    /// a prévia do arrasto, que é desenhada na hora, aparece com a foto em vez do "carregando".
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 150
        return cache
    }()

    /// A última imagem já carregada desta foto, se houver (qualquer tamanho). Serve de prévia
    /// enquanto a versão maior carrega (o visualizador em tela cheia).
    static func cached(_ assetID: String) -> UIImage? {
        cache.object(forKey: assetID as NSString)
    }

    init(assetID: String, pointSize: CGSize = CGSize(width: 150, height: 150), mode: Mode = .fill) {
        self.assetID = assetID
        self.pointSize = pointSize
        self.mode = mode
        _image = State(initialValue: Self.cache.object(forKey: assetID as NSString))
    }

    var body: some View {
        content
            // O toque fica só dentro do quadro da foto. Sem isso, uma foto muito alta em `.fill`
            // continuava recebendo toques fora do quadro (por cima da foto vizinha).
            .contentShape(Rectangle())
            .task(id: "\(assetID)#\(libraryVersion)") {
                let pixels = CGSize(width: pointSize.width * displayScale, height: pointSize.height * displayScale)
                let loaded = await PhotoLibrary.image(for: assetID, targetSize: pixels)
                if let loaded { Self.cache.setObject(loaded, forKey: assetID as NSString) }
                image = loaded
                isMissing = loaded == nil
            }
    }

    @ViewBuilder private var content: some View {
        if mode == .fit, let image {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(image.size, contentMode: .fit)
        } else {
            Rectangle()
                .fill(.fill.tertiary)
                .overlay {
                    if let image {
                        loaded(image)
                    } else if isMissing {
                        Image(systemName: "exclamationmark.triangle")
                            .foregroundStyle(.secondary)
                            .accessibilityLabel("Photo not found in your library")
                    } else {
                        ProgressView()
                    }
                }
                .clipped()
        }
    }

    @ViewBuilder private func loaded(_ image: UIImage) -> some View {
        switch mode {
        case .fill:
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        case .fit, .fitOverBlur:
            // A cópia desfocada fica no `.background`: assim ela não muda o tamanho da foto da frente
            // (num ZStack, ela crescia o conjunto e a foto da frente acabava preenchendo tudo também).
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background{
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .blur(radius: 24, opaque: true)
                        .overlay(Color.black.opacity(0.15))
                }
        }
    }
}

/// Prévia do menu de segurar uma foto: a foto inteira, no formato dela.
/// Fica numa view própria para a consulta à galeria (`fittedSize`) só rodar quando a prévia
/// aparece; escrita direto no `contextMenu`, ela rodava a cada redesenho de cada foto da grade.
struct PhotoPreview: View {
    let assetID: String

    var body: some View {
        let size = PhotoLibrary.fittedSize(for: assetID, in: CGSize(width: 340, height: 460))
        AssetImage(assetID: assetID, pointSize: size)
            .frame(width: size.width, height: size.height)
    }
}
