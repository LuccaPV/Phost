//
//  CatalogWidgetModel.swift
//  Proj06
//
//  Created by Lucca Pivoto on 22/07/25.
//
import SwiftUI
import Foundation

struct CatalogModel{
    let id: UUID = UUID()
    @State var title: String
    @State var atachedTags = TagsViewModel().tags
    @State var imageShown: Image
    @State var imagesAttached: [Image]
    
    init(title: String, atachedTags: [TagsModel] = TagsViewModel().tags, imageShown: Image, imagesAttached: [Image]) {
        self.title = title
        self.atachedTags = atachedTags
        self.imageShown = imageShown
        self.imagesAttached = imagesAttached
    }
}
