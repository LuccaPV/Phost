//
//  Catalog-ImageViewModel.swift
//  Proj06
//
//  Created by Lucca Pivoto on 28/07/25.
//
import Foundation
import SwiftUI

class Catalog_ImageViewModel: ObservableObject{
    var catalogViewModel = CatalogViewModel()
    @Published var catalogID: UUID? = nil
    @Published var imageID: UUID? = nil
    @Published var relationships: [Catalog_Image]? = nil
    
    func getRelationships(){
        relationships = Catalog_ImageDataController.shared.fetchAllRelationships()
    }
    func createRelationship(_ catalogID: UUID, _ imageID: UUID){
        let result = Catalog_ImageDataController.shared.createCatalogImageRelationship(catalogID: catalogID, imageID: imageID)
        }
    func deleteRelationship(_ catalog_Image : Catalog_Image){
        Catalog_ImageDataController.shared.saveContext()
        self.objectWillChange.send()
    }
}

