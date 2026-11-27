//
//  IdleHints.swift
//  Phost
//
//  Dicas que só aparecem quando a pessoa fica um tempo parada na tela de escolha. Enquanto ela
//  está escolhendo, as dicas ficam de fora: quem sabe o que fazer não precisa delas, e as fotos
//  usam o espaço delas.
//
//  Uso: `.idleHints(isVisible:)` na tela (liga o detector). Cada dica aparece com
//  `if idleHintsVisible { ... }`: escondida, ela sai do layout e as fotos ocupam o espaço dela.
//

import SwiftUI
import UIKit

extension EnvironmentValues {
    /// A pessoa está parada há tempo suficiente: as dicas podem aparecer.
    @Entry var idleHintsVisible = true
}

extension View {
    /// Observa os toques nesta tela e liga `isVisible` depois de `delay` sem nenhum toque.
    /// Quem está embaixo lê o mesmo valor em `\.idleHintsVisible`. Com o VoiceOver as dicas ficam sempre.
    func idleHints(isVisible: Binding<Bool>, after delay: Duration = .seconds(5)) -> some View {
        modifier(IdleHintsDetector(delay: delay, isVisible: isVisible))
    }
}

/// Mostrar e esconder as dicas muda o layout (as fotos crescem no espaço delas), então as duas
/// mudanças vêm com animação, para as fotos deslizarem de um tamanho para o outro.
private struct IdleHintsDetector: ViewModifier {
    let delay: Duration
    @Binding var isVisible: Bool
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var isTouching = false
    /// Muda a cada toque que termina: recomeça a contagem.
    @State private var activity = 0

    func body(content: Content) -> some View {
        content
            .environment(\.idleHintsVisible, isVisible || voiceOver)
            .background {
                TouchWatcher { touching in
                    isTouching = touching
                    guard !touching else { return }
                    // Esconde quando o dedo SAI, não quando encosta: se escondesse ao encostar,
                    // a carta mudaria de tamanho debaixo do dedo no começo do arraste.
                    if isVisible {
                        withAnimation(.smooth(duration: 0.3)){ isVisible = false }
                    }
                    activity += 1
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            // Ao abrir a tela e a cada vez que o dedo sai: se ninguém tocar de novo até lá, as dicas aparecem.
            .task(id: activity) {
                guard !isTouching, (try? await Task.sleep(for: delay)) != nil, !isTouching else { return }
                withAnimation(.smooth(duration: 0.45)){ isVisible = true }
            }
    }
}

// MARK: - Observar toques

/// Avisa quando um dedo encosta na janela (`true`) e quando todos saem (`false`), sem atrapalhar
/// nenhum gesto: o reconhecedor fica na janela, nunca é reconhecido e não cancela toques.
/// (Um gesto do SwiftUI aqui competia com o arraste da carta e os botões.)
private struct TouchWatcher: UIViewRepresentable {
    let onChange: (Bool) -> Void

    func makeUIView(context: Context) -> WatcherView {
        let view = WatcherView()
        view.onChange = onChange
        return view
    }

    func updateUIView(_ view: WatcherView, context: Context) {
        view.onChange = onChange
    }

    static func dismantleUIView(_ view: WatcherView, coordinator: ()) {
        view.detach()
    }

    final class WatcherView: UIView {
        var onChange: ((Bool) -> Void)?
        private lazy var observer = TouchObserver { [weak self] touching in self?.onChange?(touching) }

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) não é usado") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            detach()
            window?.addGestureRecognizer(observer)
        }

        func detach() {
            observer.view?.removeGestureRecognizer(observer)
        }
    }
}

private final class TouchObserver: UIGestureRecognizer, UIGestureRecognizerDelegate {
    private let onChange: (Bool) -> Void

    init(onChange: @escaping (Bool) -> Void) {
        self.onChange = onChange
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        delegate = self
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        onChange(true)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        finishIfAllUp(event)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        finishIfAllUp(event)
    }

    /// Só conta como "soltou" quando não sobra nenhum dedo na tela.
    private func finishIfAllUp(_ event: UIEvent) {
        let allUp = event.allTouches?.allSatisfy { $0.phase == .ended || $0.phase == .cancelled } ?? true
        guard allUp else { return }
        onChange(false)
        state = .failed // volta ao começo para observar o próximo toque
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}
