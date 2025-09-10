//
//  CatalogsWidgetViewModel.swift
//  Proj06
//
//  Created by Lucca Pivoto on 22/07/25.
//

import SwiftUI
import Foundation
import PhotosUI
import SwiftData


class CatalogViewModel: ObservableObject{
    @Environment(\.modelContext) private var context
    @Published var images: [Data?] = []
    @Published var id: UUID = UUID()
    @Published var catalogTitle: String = " "
    @Published var selectedPickerImage: PhotosPickerItem? = nil{
        didSet{
            setImage(from : selectedPickerImage)
        }
    }
    @Published var selectedUIImage: UIImage? = nil
    @Published var selectedImage: Data? = nil
    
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
    
    //This func creates catalogs and trys to saves the context
    func createCatalogs(_ catalog: CatalogModel){
        context.insert(catalog)
        do{
            try context.save()
        }
        catch{
            print("Erro ao criar o catalogo: \(error.localizedDescription)")
        }
    }
    
    //This func deletes one catalog and trys to saves the context
    func deleteCatalog(_ catalog: CatalogModel){
        context.delete(catalog)
        do{
            try context.save()
        }
        catch{
            print("Erro ao deletar o catalogo: \(error.localizedDescription)")
        }
    }
    
    //This func updates the catalog title and trys to saves the context
    func updateCatalogTitle(_ catalog: CatalogModel,_ novoValor: String){
        catalog.title = novoValor
        do{
            try context.save()
        }
        catch{
            print("Erro ao salvar o novo nome: \(error.localizedDescription)")
        }
    }
    
    //This func updates the catalog banner and trys to saves the context
    func updateCatalogBanner(_ catalog: CatalogModel,_ novoValor: Data){
        catalog.imageShown = novoValor
        do{
            try context.save()
        }
        catch{
            print("Erro ao salvar a nova imagem de capa: \(error.localizedDescription)")
        }
    }
    
    //This func updates the images inside a catalog and trys to saves the context
    func updateCatalogImages(_ catalog: CatalogModel,_ novoValor: [Data]){
        catalog.images = novoValor
        do{
            try context.save()
        }
        catch{
            print("Erro ao salvar o novo vetor de imagens: \(error.localizedDescription)")
        }
    }
    
    func imageToData(_ userImage: UIImage) -> Data{
        var result: Data = Data()
        result = userImage.pngData() ?? Data()
        return result
    }
    
    func dataToImage(_ userData: Data) -> UIImage{
        let result = UIImage(data : userData)
        return result ?? UIImage()
    }
}



