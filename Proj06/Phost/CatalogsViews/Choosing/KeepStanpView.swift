//
//  Untitled.swift
//  Proj06
//
//  Created by Lucca Pivoto on 31/07/25.
//

import SwiftUI
import Foundation

struct KeepStanpView: View{
    @Binding var xOffSet: CGFloat
    var body: some View{
        HStack{
            Text("KEEP")
                .fontWeight(.heavy)
                .foregroundStyle(.greenTag)
                .font(.title)
                .overlay {
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(.greenTag , lineWidth: 5)
                        .frame(width: 100 , height: 48)
                }
                .rotationEffect(.degrees(-45))
                .opacity(Double(xOffSet / SizeConstants.screenCutoff))
            
            Spacer()
            
            Text("NOPE")
                .fontWeight(.heavy)
                .foregroundStyle(.redTag)
                .font(.title)
                .overlay {
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(.redTag , lineWidth: 5)
                        .frame(width: 100 , height: 48)
                }
                .rotationEffect(.degrees(50))
                .opacity(Double(xOffSet / SizeConstants.screenCutoff) * -1)
            
        }
        .padding(40)
    }
}

#Preview{
    KeepStanpView(xOffSet: .constant(20))
}
