//
//  CatalogsWidgetViewModel.swift
//  Proj06
//
//  Created by Lucca Pivoto on 22/07/25.
//

import SwiftUI
import Foundation

class CatalogViewModel: ObservableObject{
    @Published var catalogTitle: String = " "
    @Published var selectedImage: Image? = Image("ImagemTeste")
    @Published var showTags: Bool = false
    //@StateObject private var coreDataController = CatalogsDataController()
    
    @Published var catalogs: [CatalogModel] = [
        CatalogModel(title : "Bloco 01", imageShown: Image("ImagemTeste"), imagesAttached: [Image("ImagemTeste") , Image("ImagemTeste")]),
        CatalogModel(title : "Bloco 02", imageShown: Image("ImagemTeste"),  imagesAttached: [Image("ImagemTeste") , Image("ImagemTeste")]) ,
        CatalogModel(title : "Bloco 03", imageShown: Image("ImagemTeste"),  imagesAttached: [Image("ImagemTeste") , Image("ImagemTeste")])
    ]
    
    //@FetchRequest(sortDescriptors: []) var students: FetchedResults<CatalogModel>

}
