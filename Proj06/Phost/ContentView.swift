//
//  ContentView.swift
//  Phost
//
//  Created by Lucca Pivoto on 14/07/25.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Query private var catalogs: [CatalogModel]

    var body: some View {
        YourCatalogsView()
            .onChange(of: scenePhase){ _, phase in
                switch phase {
                case .active:
                    // O usuário voltou: o lembrete não é mais necessário.
                    Reminder.cancel()
                case .background:
                    // Só lembra se ainda houver fotos sem escolher; fala do catálogo com mais delas.
                    let pending = catalogs
                        .map { (catalog: $0, count: $0.undecidedPhotos.count) }
                        .max { $0.count < $1.count }
                    if let pending, pending.count > 0 {
                        Reminder.schedule(catalogTitle: pending.catalog.title, pendingPhotos: pending.count)
                    }
                default:
                    break
                }
            }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: CatalogModel.self, inMemory: true)
}
