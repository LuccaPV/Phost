//
//  ImageViewModel.swift
//  Proj06
//
//  Created by Lucca Pivoto on 24/07/25.
//

import Foundation
import SwiftUI

class ImageViewModel: ObservableObject{
    @Published var id: UUID = UUID()
    @Published var userImage: Data? = nil
    @Published var images: [UserImage] = []
    

    func createImage(_ id: UUID ,_ userImage: Data){
            let result = ImageDataController.shared.createImage(id: id, attachedImage: userImage)
            self.images.append(result)
    }
    func getImage(){
        images = ImageDataController.shared.fetchAllImages()
        
    }
    func deleteImage(_ image: UserImage){
        ImageDataController.shared.deleteUserImage(image)
        self.objectWillChange.send()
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
    
    func getImagesIds(_ images: [UserImage]) -> [UUID]{
        var imagesIds: [UUID] = []
        for image in images {
            imagesIds.append(image.id ?? UUID())
        }
        return imagesIds
    }
    
    
}
