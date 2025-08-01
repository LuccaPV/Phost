//
//  SizeConstants.swift
//  Proj06
//
//  Created by Lucca Pivoto on 31/07/25.
//
import SwiftUI

/// Esta struct é encarregada de armazenar os valores de fim de tela e onde a tela acaba, para ser utilizado em outras partes do código sendo declaradas apensa 1 vez
struct SizeConstants {
    static var screenCutoff: CGFloat{
        (UIScreen.main.bounds.width / 2) * 0.8
    }
    
    static var cardWidth: CGFloat{
        UIScreen.main.bounds.width - 20
    }
    static var cardHeight: CGFloat{
        UIScreen.main.bounds.height / 1.65
    }
    
}
