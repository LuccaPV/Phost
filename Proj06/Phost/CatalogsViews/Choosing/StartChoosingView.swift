//
//  StartChoosing.swift
//  Phost
//
//  Created by Lucca Pivoto on 30/07/25.
//
import SwiftUI

/// Uma carta do swipe. Arrastar para a direita = keep, para a esquerda = nope.
/// Tudo é medido em proporção do tamanho da carta, então o gesto funciona igual em qualquer tela.
struct StartChoosing: View{
    let photo: Photo
    /// Tamanho da carta, calculado pela pilha a partir do espaço disponível.
    let cardSize: CGSize
    /// Quanto a carta anda para sair da tela (largura do espaço + a própria carta).
    let travel: CGFloat
    /// Quando deixa de ser `nil`, a carta sai sozinha para esse lado (usado pelos botões keep/nope).
    var buttonSwipe: Bool? = nil
    /// Avisa quando o dedo encosta/solta da carta (usado para esconder as escolhidas do canto).
    var onTouchChanged: (Bool) -> Void = { _ in }
    /// Chamado assim que a decisão é tomada (dedo solto ou botão), antes da carta sair da tela:
    /// o progresso e a vibração respondem na hora. `true` = keep.
    var onDecide: (_ keep: Bool) -> Void = { _ in }
    /// Toque duplo na carta (abre a foto em tela cheia para ampliar).
    var onDoubleTap: () -> Void = {}
    /// Chamado depois que a carta sai da tela. `true` = keep.
    let onSwipe: (_ keep: Bool) -> Void

    @State private var xOffSet: CGFloat
    @State private var degrees: Double
    @State private var isTouching = false

    /// - Parameter entrance: carta que volta pelo "Desfazer": nasce fora da tela, do lado por onde saiu
    ///   (`true` = direita, onde saem as mantidas), e desliza de volta para o centro.
    init(photo: Photo, cardSize: CGSize, travel: CGFloat, buttonSwipe: Bool? = nil,
         entrance: Bool? = nil,
         onTouchChanged: @escaping (Bool) -> Void = { _ in },
         onDecide: @escaping (_ keep: Bool) -> Void = { _ in },
         onDoubleTap: @escaping () -> Void = {},
         onSwipe: @escaping (_ keep: Bool) -> Void) {
        self.photo = photo
        self.cardSize = cardSize
        self.travel = travel
        self.buttonSwipe = buttonSwipe
        self.onTouchChanged = onTouchChanged
        self.onDecide = onDecide
        self.onDoubleTap = onDoubleTap
        self.onSwipe = onSwipe
        _xOffSet = State(initialValue: entrance.map { $0 ? travel : -travel } ?? 0)
        _degrees = State(initialValue: entrance.map { $0 ? 12 : -12 } ?? 0)
    }

    /// Arrastar além de 40% da largura da carta conta como decisão.
    private var cutoff: CGFloat { cardSize.width * 0.4 }

    var body: some View{
        ZStack(alignment: .top){
            AssetImage(assetID: photo.assetID, pointSize: cardSize, mode: .fitOverBlur)
            KeepStanpView(xOffSet: xOffSet, cutoff: cutoff, cardWidth: cardSize.width)
                .accessibilityHidden(true)
        }
        .frame(width: cardSize.width, height: cardSize.height)
        .clipShape(RoundedRectangle(cornerRadius: cardSize.width * 0.04, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
        .offset(x: xOffSet)
        .rotationEffect(.degrees(degrees))
        .gesture(
            // Distância mínima 0: o toque já conta, então segurar a carta parada também é detectado.
            DragGesture(minimumDistance: 0)
                .onChanged(onDragChanged)
                .onEnded(onDragEnded)
        )
        .simultaneousGesture(TapGesture(count: 2).onEnded{ onDoubleTap() })
        .onChange(of: buttonSwipe){ _, keep in
            if let keep { swipe(keep: keep) }
        }
        // Voltando pelo "Desfazer": desliza de fora da tela até o centro.
        .onAppear{
            if xOffSet != 0 && !isTouching {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.82)){
                    xOffSet = 0
                    degrees = 0
                }
            }
        }
    }
}

///Esta scruct possui diversas funções referentes principalmente ao posicionamento dos cards
extension StartChoosing {
    /// Inclinação proporcional ao quanto a carta andou, em relação à largura dela.
    func tilt(for x: CGFloat) -> Double {
        Double(x / max(cardSize.width, 1)) * 15
    }

    ///Função que defini a posição e angulação do card no centro da tela
    func returnToCenter(){
        withAnimation(.snappy){
            xOffSet = 0
            degrees = 0
        }
    }
    ///Tira o card da tela pela direita (keep) ou esquerda (nope) e avisa quem chamou assim que ele sai da tela.
    func swipe(keep: Bool){
        onDecide(keep)
        withAnimation(.snappy(duration: 0.35)){
            xOffSet = keep ? travel : -travel
            degrees = keep ? 12 : -12
        }
        // Não espera a mola terminar de assentar: em ~0,2 s a carta já está fora da tela, e esperar o fim
        // da animação deixava a tela vazia por meio segundo antes da próxima etapa (comparação, resumo).
        Task{ @MainActor in
            try? await Task.sleep(for: .milliseconds(220))
            onSwipe(keep)
        }
    }
}

extension StartChoosing {
    ///Altera gradativamente a posição e angulação do card conforme ele se move dando o efeito desejado
    func onDragChanged(_ value: _ChangedGesture<DragGesture>.Value){
        if !isTouching { isTouching = true; onTouchChanged(true) }
        xOffSet = value.translation.width
        degrees = tilt(for: value.translation.width)
    }
    ///Função que valida quando o card sairá da tela, e quando ocorrer como o app reagirá
    func onDragEnded(_ value: _ChangedGesture<DragGesture>.Value){
        isTouching = false
        onTouchChanged(false)
        let width = value.translation.width

        if abs(width) <= cutoff{
            returnToCenter()
            return
        }
        swipe(keep: width > 0)
    }
}
