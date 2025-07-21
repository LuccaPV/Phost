//
//  TagsViewModel.swift
//  Proj06
//
//  Created by Lucca Pivoto on 21/07/25.
//
import SwiftUI
import Foundation

class TagsViewModel: ObservableObject{
    
    @Published var tags: [TagsModel] = [
        TagsModel( name: "Feliz", isChecked: true, color: .yellowTag),
        TagsModel( name: "Paia" , isChecked: false, color: .greenTag) ,
        TagsModel( name: "Loucura", isChecked: false, color: .blueTag)
        ]
}
