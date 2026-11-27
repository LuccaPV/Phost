//
//  PhotoViewer.swift
//  Phost
//
//  Fotos em tela cheia, passando de uma em uma (como ver fotos no app Fotos). Pinça ou toque duplo
//  amplia; puxar a foto para cima ou para baixo fecha.
//
//  A transição é própria: a foto sai do lugar dela na tela de baixo (o cartão da grade, a carta da
//  escolha), cresce até a tela cheia enquanto o fundo escurece, e volta para lá ao fechar.
//  O zoom nativo do sistema (`.navigationTransition(.zoom)`) levava a tela preta inteira,
//  não a foto: aparecia um "cartão preto" crescendo.
//
//  Quem abre apresenta com `presentWithoutAnimation` + `.presentationBackground(.clear)`:
//  a apresentação do sistema fica instantânea e invisível, e toda a animação é esta.
//

import SwiftUI
import UIKit

/// Apresenta ou fecha a tela cheia sem a animação do sistema (ela anima sozinha).
func presentWithoutAnimation(_ change: () -> Void) {
    var transaction = Transaction()
    transaction.disablesAnimations = true
    withTransaction(transaction, change)
}

/// Onde as fotos estão na tela de baixo, em coordenadas globais. É uma classe e não um `@State`
/// comum de propósito: guardar as posições não deve redesenhar a tela a cada rolagem.
final class PhotoFrames {
    var frames: [AnyHashable: CGRect] = [:]
}

struct PhotoLightbox<Accessory: View>: View {
    let assetIDs: [String]
    /// Botão de exportar no canto. Fica de fora na tela de escolha.
    var showsExport: Bool
    /// Onde a foto está na tela de baixo (global). `nil`: ela não está visível, e a tela cheia
    /// só aparece/some no lugar, sem voar.
    let sourceFrame: (String) -> CGRect?
    /// Canto arredondado da foto na tela de baixo (o cartão da grade tem; a carta, não).
    var sourceCornerRadius: CGFloat
    /// Foto na tela agora (ao abrir e ao passar para o lado): quem abriu esconde o cartão dela
    /// e rola a grade até ele.
    var onCurrentChange: (String) -> Void
    /// A animação de fechar terminou: quem abriu tira a tela cheia (sem animação).
    let onClosed: () -> Void
    /// Barra de baixo, montada para a foto da tela. Recebe o "fechar" para poder fechar sozinha.
    let accessory: (_ assetID: String, _ close: @escaping () -> Void) -> Accessory

    private enum Phase { case opening, open, closing }
    @State private var phase: Phase = .opening
    @State private var index: Int
    @State private var container: CGRect = .zero
    @State private var didStart = false
    /// Foto que voa (a do começo ao abrir; a da tela ao fechar).
    @State private var heroID: String
    @State private var heroRect: CGRect = .zero
    @State private var heroCorner: CGFloat
    @State private var heroOpacity: Double = 1
    /// Depois de aberta, a foto que voou sai de baixo das páginas (senão aparecia ao passar de foto).
    @State private var heroRetired = false
    @State private var backdrop: Double = 0
    @State private var chromeShown = false
    /// Quanto a foto foi puxada para cima/baixo (fechar puxando).
    @State private var pull: CGFloat = 0
    /// A foto está sendo puxada de verdade (desvios de um ponto ou dois não escondem os botões).
    private var isPulling: Bool { abs(pull) > 3 }
    /// Altura ÷ largura de cada foto, lida da galeria só uma vez.
    @State private var aspects: [String: CGFloat]
    @State private var exporter = PhotoExporter()

    init(assetIDs: [String], startIndex: Int = 0, showsExport: Bool = true,
         sourceFrame: @escaping (String) -> CGRect?, sourceCornerRadius: CGFloat = 0,
         onCurrentChange: @escaping (String) -> Void = { _ in },
         onClosed: @escaping () -> Void,
         @ViewBuilder accessory: @escaping (_ assetID: String, _ close: @escaping () -> Void) -> Accessory) {
        self.assetIDs = assetIDs
        self.showsExport = showsExport
        self.sourceFrame = sourceFrame
        self.sourceCornerRadius = sourceCornerRadius
        self.onCurrentChange = onCurrentChange
        self.onClosed = onClosed
        self.accessory = accessory
        let start = assetIDs.indices.contains(startIndex) ? startIndex : 0
        _index = State(initialValue: start)
        _heroID = State(initialValue: assetIDs.isEmpty ? "" : assetIDs[start])
        _heroCorner = State(initialValue: sourceCornerRadius)
        _aspects = State(initialValue: PhotoLibrary.aspectRatios(for: assetIDs))
    }

    private var currentID: String { assetIDs.indices.contains(index) ? assetIDs[index] : heroID }

    /// O fundo clareia enquanto a foto é puxada, mostrando que soltar fecha.
    private var backdropOpacity: Double {
        backdrop * (1 - min(Double(abs(pull)) / 400, 0.6))
    }

    var body: some View {
        ZStack {
            stage
                .ignoresSafeArea()
            chrome
        }
        .statusBarHidden(phase != .closing)
        .accessibilityAction(.escape) { close() }
    }

    // MARK: Palco: fundo, páginas e a foto que voa

    private var stage: some View {
        ZStack(alignment: .topLeading) {
            Color.black.opacity(backdropOpacity)
            if phase == .open {
                pager
            }
            if heroRect != .zero && !(phase == .open && heroRetired) {
                HeroImage(assetID: heroID)
                    .id(heroID)
                    .frame(width: heroRect.width, height: heroRect.height)
                    .clipShape(RoundedRectangle(cornerRadius: heroCorner, style: .continuous))
                    .opacity(heroOpacity)
                    .offset(x: heroRect.minX, y: heroRect.minY)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
            container = frame
            if !didStart && frame.width > 0 {
                didStart = true
                open()
            }
        }
    }

    private var pager: some View {
        TabView(selection: $index) {
            ForEach(Array(assetIDs.enumerated()), id: \.offset) { position, assetID in
                ZoomablePhoto(assetID: assetID,
                              // Só enquanto aberta: ao fechar, a página ainda avisava um último
                              // "puxado = 0" ao sair, e o fundo voltava ao preto por um quadro.
                              onPull: { if phase == .open { pull = $0 } },
                              onPullRelease: { close(fromPull: $0) })
                    // A página ocupa a tela inteira, como a foto que voa. Sem isso ela ficava dentro da
                    // área segura e a foto descia uns pontos ao trocar a foto que voou pela página.
                    .ignoresSafeArea()
                    .tag(position)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Photo \(position + 1)")
                    .accessibilityAddTraits(.isImage)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .ignoresSafeArea()
        .onChange(of: index) { _, _ in onCurrentChange(currentID) }
    }

    // MARK: Botões por cima

    private var chrome: some View {
        VStack(spacing: 0) {
            ZStack {
                if assetIDs.count > 1 {
                    Text("\(index + 1) of \(assetIDs.count)")
                        .font(.headline)
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.4), radius: 4)
                }
                HStack {
                    Button { close() } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                            .frame(width: 24, height: 24)
                    }
                    .modifier(GlassCircleButton())
                    .accessibilityLabel("Close")
                    Spacer()
                    if showsExport {
                        Menu {
                            ExportButtons(assetIDs: [currentID], exporter: exporter, subject: .plain)
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                                .font(.body.weight(.semibold))
                                .frame(width: 24, height: 24)
                        }
                        .menuStyle(.button)
                        .modifier(GlassCircleButton())
                        .disabled(exporter.isBusy)
                        .accessibilityLabel("Export")
                    }
                }
            }
            .padding(.horizontal)
            .padding(.top, 4)
            Spacer(minLength: 0)
            accessory(currentID) { close() }
        }
        .environment(\.colorScheme, .dark)
        .opacity(chromeShown && !isPulling ? 1 : 0)
        .animation(.easeOut(duration: 0.18), value: isPulling)
        .allowsHitTesting(phase == .open)
        .modifier(PhotoNoticeOverlay(exporter: exporter))
    }

    // MARK: Abrir e fechar

    /// Maior retângulo com a proporção da foto que cabe na tela, centralizado (é onde a página
    /// a mostra, então a troca da foto que voou pela página não dá salto).
    private func fitRect(_ id: String) -> CGRect {
        Self.aspectFit(aspects[id] ?? 1, in: CGRect(origin: .zero, size: container.size))
    }

    /// Onde a foto aparece na tela de baixo, já nas coordenadas desta tela. `nil` se não está visível.
    private func sourceRect(_ id: String) -> CGRect? {
        guard let global = sourceFrame(id), global.width > 1, global.height > 1 else { return nil }
        let local = global.offsetBy(dx: -container.minX, dy: -container.minY)
        guard local.intersects(CGRect(origin: .zero, size: container.size)) else { return nil }
        // O cartão mostra a foto inteira dentro dele (ou é do formato dela): a foto voa desse retângulo.
        return Self.aspectFit(aspects[id] ?? 1, in: local)
    }

    private static func aspectFit(_ ratio: CGFloat, in box: CGRect) -> CGRect {
        let ratio = max(ratio, 0.01)
        let width = min(box.width, box.height / ratio)
        let height = width * ratio
        return CGRect(x: box.midX - width / 2, y: box.midY - height / 2, width: width, height: height)
    }

    private static func shrunk(_ rect: CGRect, by scale: CGFloat) -> CGRect {
        rect.insetBy(dx: rect.width * (1 - scale) / 2, dy: rect.height * (1 - scale) / 2)
    }

    private func open() {
        onCurrentChange(heroID)
        let target = fitRect(heroID)
        if let source = sourceRect(heroID) {
            heroRect = source
        } else {
            heroRect = Self.shrunk(target, by: 0.9)
            heroOpacity = 0
        }
        // Um quadro depois: a foto aparece primeiro no lugar de origem e só então anima.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(16))
            withAnimation(.spring(response: 0.42, dampingFraction: 0.86), completionCriteria: .logicallyComplete) {
                heroRect = target
                heroCorner = 0
                heroOpacity = 1
                backdrop = 1
            } completion: {
                phase = .open
                // As páginas já desenharam por cima: a foto que voou pode sair de baixo delas.
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(150))
                    heroRetired = true
                }
            }
            withAnimation(.easeOut(duration: 0.25).delay(0.12)) { chromeShown = true }
        }
    }

    /// Fecha: a foto da tela volta para o lugar dela na tela de baixo (ou some no lugar, se ele
    /// não estiver visível). `fromPull`: quanto ela estava puxada, para sair de onde o dedo soltou.
    private func close(fromPull: CGFloat = 0) {
        guard phase == .open else { return }
        let id = currentID
        heroID = id
        heroRect = fitRect(id).offsetBy(dx: 0, dy: fromPull)
        heroCorner = 0
        heroOpacity = 1
        heroRetired = false
        phase = .closing
        withAnimation(.easeOut(duration: 0.15)) { chromeShown = false }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(16))
            let target = sourceRect(id)
            // `.logicallyComplete`: segue assim que a foto chegou (esperar a mola assentar de todo
            // deixava quase 1 s parado antes da carta sair, quando a pessoa decidiu na tela cheia).
            withAnimation(.spring(response: 0.36, dampingFraction: 0.9), completionCriteria: .logicallyComplete) {
                if let target {
                    heroRect = target
                    heroCorner = sourceCornerRadius
                } else {
                    heroRect = Self.shrunk(fitRect(id), by: 0.9)
                    heroOpacity = 0
                }
                backdrop = 0
                pull = 0
            } completion: {
                // A foto some no mesmo quadro em que o cartão reaparece embaixo dela. O sistema ainda
                // anima a saída da tela cheia (desliza para baixo) mesmo sem animação pedida: assim ela
                // sai vazia e ninguém vê a foto "caindo".
                presentWithoutAnimation{ heroOpacity = 0 }
                onClosed()
            }
        }
    }
}

extension PhotoLightbox where Accessory == EmptyView {
    init(assetIDs: [String], startIndex: Int = 0, showsExport: Bool = true,
         sourceFrame: @escaping (String) -> CGRect?, sourceCornerRadius: CGFloat = 0,
         onCurrentChange: @escaping (String) -> Void = { _ in },
         onClosed: @escaping () -> Void) {
        self.init(assetIDs: assetIDs, startIndex: startIndex, showsExport: showsExport,
                  sourceFrame: sourceFrame, sourceCornerRadius: sourceCornerRadius,
                  onCurrentChange: onCurrentChange, onClosed: onClosed) { _, _ in EmptyView() }
    }
}

/// Botão redondo de vidro (iOS 26) ou com material desfocado (antes).
private struct GlassCircleButton: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.buttonStyle(.glass).buttonBorderShape(.circle)
        } else {
            content.buttonStyle(.plain)
                .foregroundStyle(.white)
                .padding(10)
                .background(.ultraThinMaterial, in: Circle())
        }
    }
}

// MARK: - A foto que voa

/// Começa com a versão já carregada (a da grade ou da carta) e troca por uma maior.
private struct HeroImage: View {
    let assetID: String
    @State private var image: UIImage?

    init(assetID: String) {
        self.assetID = assetID
        _image = State(initialValue: AssetImage.cached(assetID))
    }

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable()
            } else {
                Color(white: 0.12)
            }
        }
        .task(id: assetID) {
            if let loaded = await PhotoLibrary.image(for: assetID, targetSize: CGSize(width: 1200, height: 1200)) {
                image = loaded
            }
        }
    }
}

// MARK: - Foto com zoom

/// Uma foto da galeria que amplia com pinça e toque duplo. Começa com a versão pequena que já
/// estiver carregada (a da grade ou da carta) e troca pela grande quando ela chega.
private struct ZoomablePhoto: View {
    let assetID: String
    var onPull: (CGFloat) -> Void
    var onPullRelease: (CGFloat) -> Void
    @State private var image: UIImage?
    @State private var isMissing = false

    /// Lado maior pedido à galeria, em pixels: dá para ampliar sem borrar e sem pesar demais.
    private static let maxPixels: CGFloat = 2400

    init(assetID: String, onPull: @escaping (CGFloat) -> Void, onPullRelease: @escaping (CGFloat) -> Void) {
        self.assetID = assetID
        self.onPull = onPull
        self.onPullRelease = onPullRelease
        _image = State(initialValue: AssetImage.cached(assetID))
    }

    var body: some View {
        ZoomableImage(image: image, onPull: onPull, onPullRelease: onPullRelease)
            .overlay {
                if image == nil {
                    if isMissing {
                        Label("Photo not found in your library", systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.secondary)
                    } else {
                        ProgressView()
                    }
                }
            }
            .task(id: assetID) {
                let loaded = await PhotoLibrary.image(for: assetID,
                                                      targetSize: CGSize(width: Self.maxPixels, height: Self.maxPixels))
                if let loaded {
                    image = loaded
                } else if image == nil {
                    isMissing = true
                }
            }
    }
}

/// O zoom fica com o `UIScrollView`: pinça, arrastar a foto ampliada, toque duplo e o "quique"
/// nas bordas funcionam como no app Fotos, e convivem com a troca de página do `TabView`.
private struct ZoomableImage: UIViewRepresentable {
    let image: UIImage?
    var onPull: (CGFloat) -> Void
    var onPullRelease: (CGFloat) -> Void

    func makeUIView(context: Context) -> ZoomScrollView { ZoomScrollView() }

    func updateUIView(_ view: ZoomScrollView, context: Context) {
        view.onPull = onPull
        view.onPullRelease = onPullRelease
        view.setImage(image)
    }
}

final class ZoomScrollView: UIScrollView, UIScrollViewDelegate {
    private let imageView = UIImageView()
    /// Tamanho da tela em que a foto foi encaixada pela última vez (refaz ao girar o celular).
    private var fittedSize: CGSize = .zero
    /// Sem zoom, a foto pode ser puxada para cima/baixo: avisa quanto, e se soltar deve fechar.
    var onPull: ((CGFloat) -> Void)?
    var onPullRelease: ((CGFloat) -> Void)?

    /// Puxar além disso (ou rápido o bastante) e soltar fecha a tela cheia.
    private static let pullToClose: CGFloat = 90

    override init(frame: CGRect) {
        super.init(frame: frame)
        delegate = self
        minimumZoomScale = 1
        maximumZoomScale = 4
        bouncesZoom = true
        alwaysBounceVertical = true
        isDirectionalLockEnabled = true
        decelerationRate = .fast
        showsHorizontalScrollIndicator = false
        showsVerticalScrollIndicator = false
        contentInsetAdjustmentBehavior = .never
        backgroundColor = .clear
        imageView.contentMode = .scaleAspectFit
        addSubview(imageView)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(doubleTapped))
        doubleTap.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTap)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

    private var isAtFit: Bool { zoomScale <= minimumZoomScale + 0.01 }

    /// Quanto a foto está puxada para baixo (positivo) ou para cima (negativo), sem zoom.
    private var pullDistance: CGFloat { -(contentOffset.y + contentInset.top) }

    func setImage(_ image: UIImage?) {
        guard imageView.image !== image else { return }
        let isFirst = imageView.image == nil
        imageView.image = image
        // A versão grande chegando depois da prévia tem o mesmo formato: troca sem mexer no zoom.
        if isFirst {
            fittedSize = .zero
            setNeedsLayout()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.size != fittedSize, bounds.width > 0, bounds.height > 0,
              let image = imageView.image, image.size.width > 0, image.size.height > 0 else { return }
        fittedSize = bounds.size
        zoomScale = 1
        let scale = min(bounds.width / image.size.width, bounds.height / image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        imageView.frame = CGRect(origin: .zero, size: size)
        contentSize = size
        centerImage()
        contentOffset = CGPoint(x: -contentInset.left, y: -contentInset.top)
    }

    /// Enquanto a foto é menor que a tela, as margens a mantêm no meio.
    private func centerImage() {
        let dx = max((bounds.width - contentSize.width) / 2, 0)
        let dy = max((bounds.height - contentSize.height) / 2, 0)
        contentInset = UIEdgeInsets(top: dy, left: dx, bottom: dy, right: dx)
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }

    func scrollViewDidZoom(_ scrollView: UIScrollView) { centerImage() }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard isAtFit, fittedSize != .zero else { return }
        onPull?(pullDistance)
    }

    func scrollViewWillEndDragging(_ scrollView: UIScrollView, withVelocity velocity: CGPoint,
                                   targetContentOffset: UnsafeMutablePointer<CGPoint>) {
        guard isAtFit else { return }
        let pull = pullDistance
        // Velocidade positiva = dedo subindo. Fecha se puxou bastante, ou se jogou na mesma direção.
        let flung = (pull > 24 && velocity.y < -1) || (pull < -24 && velocity.y > 1)
        if abs(pull) > Self.pullToClose || flung {
            onPullRelease?(pull)
        }
    }

    /// Toque duplo: amplia no ponto tocado; ampliada, volta ao tamanho da tela.
    @objc private func doubleTapped(_ gesture: UITapGestureRecognizer) {
        if !isAtFit {
            setZoomScale(minimumZoomScale, animated: true)
        } else {
            let point = gesture.location(in: imageView)
            let scale: CGFloat = 2.5
            let size = CGSize(width: bounds.width / scale, height: bounds.height / scale)
            zoom(to: CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2,
                            width: size.width, height: size.height), animated: true)
        }
    }
}
