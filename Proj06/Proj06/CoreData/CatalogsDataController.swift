//
//  CoreDataCatalogsViewModel.swift
//  Proj06
//
//  Created by Lucca Pivoto on 23/07/25.

import CoreData
import SwiftUI
import Foundation

class CatalogsDataController {
    static let shared = CatalogsDataController()
    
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
    
    ///Esta função esta encarregada de salvaro estado atual da viewContext no coreData caso alguma alteração seja feita e caso não tenha sucesso, retorna o respectivo erro.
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
    
    func createCatalog(title: String, imageShown: Data, imagesAttached: [Data], id: UUID, attachedTags: UUID ) -> Catalog {
        let catalog = Catalog(context: viewContext)
        
        catalog.title = title
        catalog.imageShown = imageShown
        catalog.imagesAttached = imagesAttached
        catalog.id = id
        catalog.attachedTags = attachedTags
        
        saveContext()
        return catalog
    }
    
    func fetchAllCatalogs() -> [Catalog] {
        let fetchRequest: NSFetchRequest<Catalog> = Catalog.fetchRequest()
        
        do {
            let result = try viewContext.fetch(fetchRequest)
            return result
        } catch {
            print("Error fetching ToDos: \(error.localizedDescription)")
            return []
        }
    }
    
    func deleteToDo(_ catalog: Catalog) {
        viewContext.delete(catalog)
        
        saveContext()
    }
}

