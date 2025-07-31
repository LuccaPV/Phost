//
//  CatalogsWidgetViewModel.swift
//  Proj06
//
//  Created by Lucca Pivoto on 22/07/25.
//

import SwiftUI
import Foundation
import PhotosUI

class CatalogViewModel: ObservableObject{
//    @Published var tagsViewModel = TagsViewModel()
    @Published var imageViewModel = ImageViewModel()
//    @Published var attachedTags: String = " "
    @Published var id: UUID = UUID()
    @Published var catalogs: [Catalog] = []
    @Published var catalogTitle: String = " "
    @Published var selectedPickerImage: PhotosPickerItem? = nil{
        didSet{
            setImage(from : selectedPickerImage)
        }
    }
    @Published var selectedUIImage: UIImage? = nil
    @Published var selectedImage: Data? = nil
    @Published var showTags: Bool = false
    
    func setImage(from selection : PhotosPickerItem? ){
        guard let selection else{ return }
        
        Task{
            if let data = try? await selection.loadTransferable(type: Data.self){
                if let uiImage = UIImage(data: data){
                    selectedUIImage = uiImage
                    return
                }
            }
        }
    }
    func getCatalog() {
        catalogs = CatalogsDataController.shared.fetchAllCatalogs()
        print(catalogs)
    }
    
    func createCatalogs(id: UUID/*, atachedTags: String*/, catalogTitle: String, imageShown: Data){
        let result = CatalogsDataController.shared.createCatalog(title: catalogTitle, imageShown: imageShown, id: UUID())
        self.catalogs.append(result)
    }
    func deleteAll(_ catalogs: [Catalog]){
        for catalogo in catalogs{
            deleteCatalog(catalogo)
        }
    }
    func deleteCatalog(_ catalog: Catalog){
        CatalogsDataController.shared.deleteToDo(catalog)
        self.objectWillChange.send()
    }
    
    func apendTagsUIids(_ tags: [TagsModel]) -> [UUID]{
        var result : [UUID] = []
        for tag in tags{
            result.append(tag.id)
        }
        return result
    }
}
