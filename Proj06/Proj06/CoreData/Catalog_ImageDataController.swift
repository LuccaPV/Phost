//
//  Untitled.swift
//  Proj06
//
//  Created by Lucca Pivoto on 28/07/25.
//
import CoreData
import SwiftUI
import Foundation

class Catalog_ImageDataController {
    static let shared = Catalog_ImageDataController()
    
    let persistentContainer: NSPersistentContainer
    var viewContext: NSManagedObjectContext {
        persistentContainer.viewContext
    }
    
    private init() {
        persistentContainer = NSPersistentContainer(name: "CatalogCoreData")
        persistentContainer.loadPersistentStores { _, error in
            if let error = error {
                fatalError("Core Data failed to load: \(error.localizedDescription)")
            }
        }
    }
    
    ///Esta função esta encarregada de salvar o estado atual da viewContext no coreData caso alguma alteração seja feita e caso não tenha sucesso, retorna o respectivo erro.
    ///
    func saveContext() {
        if viewContext.hasChanges {
            do {
                try viewContext.save()
            } catch {
                print("Error saving context: \(error.localizedDescription)")
            }
        }
    }
    
    func createCatalogImageRelationship(catalogID: UUID , imageID: UUID) -> Catalog_Image {
        let catalog_Image = Catalog_Image(context: viewContext)
        
        catalog_Image.catalogID = catalogID
        catalog_Image.imageID = imageID
        
        saveContext()
        return catalog_Image
    }
    
    func fetchAllRelationships() -> [Catalog_Image] {
        let fetchRequest: NSFetchRequest<Catalog_Image> = Catalog_Image.fetchRequest()
        
        do {
            let result = try viewContext.fetch(fetchRequest)
            return result
        } catch {
            print("Error fetching Catalog_Images: \(error.localizedDescription)")
            return []
        }
    }
    
    func deleteCatalogImages(_ catalog_images: Catalog_Image) {
        viewContext.delete(catalog_images)
        
        saveContext()
    }
}


