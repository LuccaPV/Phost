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
                Image("ImagemTeste")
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
extension StartChoosing {
    func returnToCenter(){
        xOffSet = 0
        degrees = 0
    }
    
    func swipeRight(){
        xOffSet = 500
        degrees = 12
    }
    
    func swipeLeft(){
        xOffSet = -500
        degrees = -12
    }
}

extension StartChoosing {
    func onDragChanged(_ value: _ChangedGesture<DragGesture>.Value){
        xOffSet = value.translation.width
        degrees = Double(value.translation.width / 25)
    }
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
