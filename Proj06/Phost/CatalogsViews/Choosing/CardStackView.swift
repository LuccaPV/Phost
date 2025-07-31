//
//  CardStackView.swift
//  Proj06
//
//  Created by Lucca Pivoto on 31/07/25.
//
import Foundation
import SwiftUI

struct CardStackView: View{
    var body: some View{
        VStack{
            ZStack{
                ForEach(0 ..< 10){ card in
                    StartChoosing()
                }
            }
            CardImageIndicator(currentImageIndex: 5, imageCount: 10)
        }
    }
}

#Preview {
    CardStackView()
}
