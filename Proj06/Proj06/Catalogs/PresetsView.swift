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
    var imageWidth: CGFloat = 90
    var imageHeight: CGFloat = 62
    @State var selectedImage: Image? = Image("ImagemTeste")
    var body: some View{
        VStack{
            ZStack{
                RoundedRectangle(cornerRadius: 20)
                    .frame(width: widthRoundedRectangle , height: heightRoundeRectangle)
                    .foregroundStyle(.complementar)
            if let selectedImage{
                selectedImage
                    .resizable()
                    .frame(width: imageWidth, height: imageHeight)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                
            }
        }
    }
}

#Preview(){
    PresetsView()
}
