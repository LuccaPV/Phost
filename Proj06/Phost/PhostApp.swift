//
//  Proj06App.swift
//  Proj06
//
//  Created by Lucca Pivoto on 14/07/25.
//

import SwiftUI
import SwiftData

@main
struct PhostApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [CatalogModel.self, Photo.self])
    }
}

#Preview(){
    YourCatalogsView()
}
