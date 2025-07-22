//
//  Catalog.swift
//  Proj06
//
//  Created by Lucca Pivoto on 14/07/25.
//
import SwiftUI
import Foundation

struct SheetCatalogView: View{
    @State var showTags: Bool = false
    @StateObject var viewModel = TagsViewModel()
    @State var selectedImage: Image? = Image("ImagemTeste")
    var imageWidth: CGFloat = 156
    var imageHeight: CGFloat = 130
    @State var catalogTitle: String = ""
    let limitTxt: Int = 20
    @State var selectedTag: [String] = ["aaaa" , "aaaaa"]
    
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
            Text(catalogTitle.isEmpty ? " " : catalogTitle)
                .font(.system(size : 32))
                .fontWeight(.semibold)
            List{
                Section(header: Text("Presets")
                    .headerProminence(.increased)
                    .font(.system(size: 24))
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
                Section(header: Text("Catalog title")
                    .headerProminence(.increased)
                    .font(.system(size: 24))
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)){
                        TextField("Write something (15 max)", text: $catalogTitle)
                            .onChange(of: catalogTitle, {
                                catalogTitle = String(catalogTitle.prefix(limitTxt))
                            })
                    }
                Section(header: Text("Catalog Tags")
                    .headerProminence(.increased)
                    .font(.system(size: 24))
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)){
                        Button {
                            showTags.toggle()
                        }
                        
                        label: {Image(systemName: "chevron.down")
                        }
                        .contextMenu{
                            ForEach(viewModel.tags , id:\.id){tag in
                                if tag.isChecked{
                                    SheetTagView()
                                }
                            }
                        }
                    }
            }
        }
    }
}

#Preview {
    SheetCatalogView()
}
