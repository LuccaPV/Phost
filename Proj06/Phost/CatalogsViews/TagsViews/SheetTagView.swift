////
////  Tags.swift
////  Proj06
////
////  Created by Lucca Pivoto on 15/07/25.
////
//import SwiftUI
//import Foundation
//
//struct SheetTagView: View{
//    @StateObject var viewModel = TagsViewModel()
//    var tagColor: Color?
//    var tagTitle: String?
//    
//    init(tagColor: Color?, tagTitle: String?) {
//        self.tagColor = tagColor
//        self.tagTitle = tagTitle
//    }
//    var body: some View{
//            ZStack(){
//                RoundedRectangle(cornerRadius: 22)
//                    .frame(width: 136 , height: 24)
//                    .foregroundStyle(tagColor ?? Color.red)
//                Text(tagTitle ?? " ")
//                    .font(.system(size: 18))
//                    .fontWeight(.semibold)
//            }
//        }
//    }
//
//#Preview {
//    SheetTagView(tagColor: .blueTag, tagTitle: "aaaaaa")
//}
