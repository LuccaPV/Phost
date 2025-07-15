//
//  TagsModel.swift
//  Proj06
//
//  Created by Lucca Pivoto on 15/07/25.
//

import SwiftUI
import Foundation

struct TagsModel{
    
    let id : UUID = UUID()
    let name : String
    let isChecked : Bool
    let color : Color
    
    init(){
        name = "informe um nome para tag"
        isChecked = false
        color = .yellowTag
    }
    
    init(name: String, isChecked: Bool , color : Color) {
        self.name = name
        self.isChecked = isChecked
        self.color = color
    }
}

var tags: [TagsModel] = [
    TagsModel( name: "Feliz", isChecked: false, color: .yellowTag),
    TagsModel( name: "Paia" , isChecked: false, color: .blueTag)
    ]

