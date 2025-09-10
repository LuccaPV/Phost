//
//  CatalogWidgetModel.swift
//  Proj06
//
//  Created by Lucca Pivoto on 22/07/25.
//
import Foundation
import SwiftData

@Model
class CatalogModel: Identifiable{
    var id: UUID = UUID()
    var title: String
    var imageShown: Data?
    var images: [Data?]
    
    
    init(title: String, imageShown: Data?, images: [Data?]) {
        self.title = title
        self.imageShown = imageShown
        self.images = images
    }
}
