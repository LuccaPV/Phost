//
//  StartChoosing.swift
//  Phost
//
//  Created by Lucca Pivoto on 30/07/25.
//
import SwiftUI

/// Uma carta do swipe. Arrastar para a direita = keep, para a esquerda = nope.
struct StartChoosing: View{
    let photo: Photo
    /// Chamado depois que a carta sai da tela. `true` = keep.
    let onSwipe: (_ keep: Bool) -> Void

    @State private var xOffSet: CGFloat = 0
    @State private var degrees: Double = 0
    var body: some View{
        ZStack(alignment: .top){
            AssetImage(assetID: photo.assetID,
                       pointSize: CGSize(width: SizeConstants.cardWidth, height: SizeConstants.cardHeight))
            KeepStanpView(xOffSet: $xOffSet)
        }
        .frame(width: SizeConstants.cardWidth , height: SizeConstants.cardHeight)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .offset(x: xOffSet)
        .rotationEffect(.degrees(degrees))
        .gesture(
            DragGesture()
                .onChanged(onDragChanged)
                .onEnded(onDragEnded)
        )
    }
}

///Esta scruct possui diversas funções referentes principalmente ao posicionamento dos cards
extension StartChoosing {
    ///Função que defini a posição e angulação do card no centro da tela
    func returnToCenter(){
        withAnimation(.snappy){
            xOffSet = 0
            degrees = 0
        }
    }
    ///Tira o card da tela pela direita (keep) ou esquerda (nope) e avisa quem chamou quando a animação acabar.
    func swipe(keep: Bool){
        withAnimation(.snappy){
            xOffSet = keep ? 500 : -500
            degrees = keep ? 12 : -12
        } completion: {
            onSwipe(keep)
        }
    }
}

extension StartChoosing {
    ///Altera gradativamente a posição e angulação do card conforme ele se move dando o efeito desejado
    func onDragChanged(_ value: _ChangedGesture<DragGesture>.Value){
        xOffSet = value.translation.width
        degrees = Double(value.translation.width / 25)
    }
    ///Função que valida quando o card sairá da tela, e quando ocorrer como o app reagirá
    func onDragEnded(_ value: _ChangedGesture<DragGesture>.Value){
        let width = value.translation.width

        if abs(width) <= abs(SizeConstants.screenCutoff){
            returnToCenter()
            return
        }
        swipe(keep: width > 0)
    }
}
