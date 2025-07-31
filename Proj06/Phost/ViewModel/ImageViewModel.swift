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
    

    func imageToData(_ userImage: UIImage) -> Data{
        var result: Data = Data()
        result = userImage.pngData() ?? Data()
        return result
    }
    
    
}
