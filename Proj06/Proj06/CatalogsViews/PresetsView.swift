//
//  PresetsView.swift
//  Proj06
//
//  Created by Lucca Pivoto on 14/07/25.
//
import SwiftUI
import Foundation

struct PresetsView: View{
    var widthRoundedRectangle: CGFloat = 131
    var heightRoundeRectangle: CGFloat = 80
    @State var selectedImage: Image? = Image("ImagemTeste")
    var body: some View{
        VStack{
            if let selectedImage{
                selectedImage
                    .resizable()
                    .frame(width: widthRoundedRectangle , height: heightRoundeRectangle)
                    .clipShape(
                        RoundedRectangle(cornerRadius: 15))
                
            }
            
        }
    }
}

#Preview(){
    PresetsView()
}
