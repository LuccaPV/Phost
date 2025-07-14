//
//  Catalog.swift
//  Proj06
//
//  Created by Lucca Pivoto on 14/07/25.
//
import SwiftUI
import Foundation

struct Catalog: View{
    @State var selectedImage: Image? = Image("ImagemTeste")
    var imageWidth: CGFloat = 156
    var imageHeight: CGFloat = 130
    @State var catalogTitle: String = "Bloco06"
    
    var body: some View {
        VStack{
            Text("Chose your bundle")
                .font(.system(size : 20))
                .fontWeight(.medium)
            ZStack{
                RoundedRectangle(cornerRadius: 15)
                    .frame(width: 234 , height: 186)
                    .foregroundStyle(.complementar)
                VStack(){
                    if let selectedImage{
                        selectedImage
                            .resizable()
                            .frame(width: imageWidth, height: imageHeight)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    Text("or select a file from your iPhone")
                        .italic()
                        .font(.system(size : 13))
                }
            }
            Text(catalogTitle)
                .font(.system(size : 32))
                .fontWeight(.semibold)
            List {
                Section(header: Text("Presets")
                    .font(.system(size: 20))
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)){
                    ScrollView(.horizontal , showsIndicators: false){
                        HStack(spacing: 14){
                            PresetsView()
                            PresetsView()
                            PresetsView()
                        }
                    }
                }
            }
            
        }
    }
}
#Preview {
    Catalog()
}
