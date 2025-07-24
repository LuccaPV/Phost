//
//  CatalogsWidgetViewModel.swift
//  Proj06
//
//  Created by Lucca Pivoto on 22/07/25.
//

import SwiftUI
import Foundation

class CatalogViewModel: ObservableObject{
    @Published var tagsViewModel = TagsViewModel()
    @Published var dateVector : [Data] = []
    @Published var attachedTags: [UUID] = []
    @Published var id: UUID = UUID()
    @Published var catalogs: [Catalog] = []
    @Published var catalogTitle: String = " "
    @Published var selectedImage: UIImage = UIImage(imageLiteralResourceName: "ImagemTeste")
    @Published var attachedImages: [UIImage] = [UIImage(imageLiteralResourceName:"ImagemTeste") , UIImage(imageLiteralResourceName:"ImagemTeste")]
    @Published var showTags: Bool = false
   
    
//    @Published var catalogsEx: [CatalogModel] = [
//        CatalogModel(title : "Bloco 01", imageShown: Image("ImagemTeste"), imagesAttached: [Image("ImagemTeste") , Image("ImagemTeste")]),
//        CatalogModel(title : "Bloco 02", imageShown: Image("ImagemTeste"),  imagesAttached: [Image("ImagemTeste") , Image("ImagemTeste")]) ,
//        CatalogModel(title : "Bloco 03", imageShown: Image("ImagemTeste"),  imagesAttached: [Image("ImagemTeste") , Image("ImagemTeste")])
//    ]
    
    func getCatalog() {
        catalogs = CatalogsDataController.shared.fetchAllCatalogs()
    }
    
    func createCatalogs(id: UUID, atachedTags: UUID, catalogTitle: String , imagesAttached: [Data], imageShown: Data){
        let result = CatalogsDataController.shared.createCatalog(title: catalogTitle, imageShown: imageShown, imagesAttached: imagesAttached, id: UUID(), attachedTags: UUID())
    }
    func deleteCatalog(_ catalog: Catalog){
        CatalogsDataController.shared.saveContext()
        self.objectWillChange.send()
    }
    
    func apendTagsUIids(_ tags: [TagsModel]) -> [UUID]{
        var result : [UUID] = []
        for tag in tags{
            result.append(tag.id)
        }
        return result
    }
    func vectorToData(_ vetor: [UIImage]) -> [Data]{
        var dateVector: [Data] = []
        for image in vetor{
            dateVector.append(image.pngData() ?? Data())
        }
        self.dateVector = dateVector
    }
}
