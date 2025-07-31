////
////  TagsViewModel.swift
////  Proj06
////
////  Created by Lucca Pivoto on 21/07/25.
////
//import SwiftUI
//import Foundation
//
//class TagsViewModel: ObservableObject{
//    
//    @Published var id: UUID = UUID()
//    @Published var name: String = " "
//    
//    @Binding var happy: Bool
//    @Binding var sad: Bool
//    @Binding var crazy: Bool
//    @Binding var aaaa: Bool
//    
//    init(id: UUID, name: String, happy: Bool, sad: Bool, crazy: Bool, aaaa: Bool, color: Color? = nil, tags: [TagsModel]) {
//        self.id = id
//        self.name = name
//        self.happy = happy
//        self.sad = sad
//        self.crazy = crazy
//        self.aaaa = aaaa
//        self.color = color
//        self.tags = tags
//    }
//    
//    @Published var color: Color? = nil
//    @State var tags: [TagsModel] = [
//        TagsModel( name: "Feliz", isChecked: happy, color: .yellowTag),
//        TagsModel( name: "Paia" , isChecked: sad, color: .greenTag) ,
//        TagsModel( name: "Loucura", isChecked: crazy, color: .blueTag) ,
//        TagsModel(name: "aaaaaa", isChecked: aaaa, color: .redTag)
//        ]
//    
//    func getIsChecked(_ tags: [TagsModel]) -> [Bool]{
//        var result: [Bool] = []
//        for tag in tags {
//            result.append(tag.isChecked)
//        }
//        return result
//    }
//    func toggleIsChecked(_ ischecked: Bool) -> Bool{
//        var result = ischecked
//        result.toggle()
//        return result
//    }
//
//}
