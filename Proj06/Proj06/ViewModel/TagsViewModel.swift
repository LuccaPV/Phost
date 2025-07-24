//
//  TagsViewModel.swift
//  Proj06
//
//  Created by Lucca Pivoto on 21/07/25.
//
import SwiftUI
import Foundation

class TagsViewModel: ObservableObject{
    
    @Published var id: UUID = UUID()
    @Published var tags: [TagsModel] = [
        TagsModel( name: "Feliz", isChecked: true, color: .yellowTag),
        TagsModel( name: "Paia" , isChecked: true, color: .greenTag) ,
        TagsModel( name: "Loucura", isChecked: true, color: .blueTag)
        ]
    

}
