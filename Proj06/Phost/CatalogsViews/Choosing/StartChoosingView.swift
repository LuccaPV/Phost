//
//  StartChoosing.swift
//  Proj06
//
//  Created by Lucca Pivoto on 30/07/25.
//
import SwiftUI
import Foundation

struct StartChoosing: View{
    @State private var xOffSet: CGFloat = 0
    @State private var degrees: Double = 0
    var body: some View{
        ZStack(alignment: .bottom){
            ZStack(alignment: .top){
                    Image("ImagemTeste01 1")
                    .resizable()
                    .scaledToFit()
                KeepStanpView(xOffSet: $xOffSet)
            }.clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .frame(width: SizeConstants.cardWidth , height: SizeConstants.cardHeight)
        .offset(x: xOffSet)
        .rotationEffect(.degrees(degrees))
        .animation(.snappy , value: xOffSet)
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
        xOffSet = 0
        degrees = 0
    }
    ///Função que defini os valores de posição e angulação para quando o card sairá de tela.(Direita)
    func swipeRight(){
        xOffSet = 500
        degrees = 12
    }
    ///Função que defini os valores de posição e angulação para quando o card sairá de tela.(Direita)
    func swipeLeft(){
        xOffSet = -500
        degrees = -12
    }
}

extension StartChoosing {
    ///Altera gradativamente a posição e angulac1ão do card conforme ele se move dando o efeito desejado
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
        if width >= SizeConstants.screenCutoff{
            swipeRight()
        } else {
            swipeLeft()
        }
    }
}


#Preview {
    StartChoosing()
}
