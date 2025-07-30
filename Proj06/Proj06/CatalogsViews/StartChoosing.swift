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
    @State private var degrees: Double = 10
    var body: some View{
        ZStack(){
            RoundedRectangle(cornerRadius: 15)
                .frame(width: 300 , height: 600)
                .foregroundStyle(.red)
            RoundedRectangle(cornerRadius: 15)
                .frame(width: 300 , height: 600)
                .foregroundStyle(.blue)
        }
        .offset(x: xOffSet)
        .rotationEffect(.degrees(degrees))
        .gesture(
            DragGesture()
                .onChanged({value in
                    withAnimation(.snappy){
                        xOffSet = value.translation.width
                        degrees = Double(value.translation.width / 25)
                    }
                })
        )
    }
}

//private extension 

#Preview {
    StartChoosing()
}
