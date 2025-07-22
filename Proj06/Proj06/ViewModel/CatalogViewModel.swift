//
//  CatalogsWidgetViewModel.swift
//  Proj06
//
//  Created by Lucca Pivoto on 22/07/25.
//

import SwiftUI
import Foundation

class CatalogViewModel: ObservableObject{
    
    @Published var catalogs: [CatalogModel] = [
        CatalogModel(title : "Bloco 01", imageShown: Image("ImagemTeste")),
        CatalogModel(title : "Bloco 02", imageShown: Image("ImagemTeste")) ,
        CatalogModel(title : "Bloco 03", imageShown: Image("ImagemTeste"))
    ]
}
