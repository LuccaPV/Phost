//
//  ImageDataController.swift
//  Proj06
//
//  Created by Lucca Pivoto on 24/07/25.
//
import CoreData
import Foundation

class ImageDataController {
    static let shared = ImageDataController()
    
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
    
    func saveContext() {
        if viewContext.hasChanges {
            do {
                try viewContext.save()
            } catch {
                print("Error saving context: \(error.localizedDescription)")
            }
        }
    }
    
    func createImage(id: UUID, image: Data) -> UserImage {
        let image = UserImage(context: viewContext)
        
        image.id = id
        image.image = image
        
        
        saveContext()
        return image
    }
}
